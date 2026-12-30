import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/bag/widgets/bag_item_card.dart';
import 'package:ecormmerce_ma/screens/bag/widgets/bag_order_summary.dart';
import 'package:ecormmerce_ma/screens/bag/widgets/bag_promo_code_input.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/checkout/widgets/checkout_step_header.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_size_selector.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/app_wireframe.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:ecormmerce_ma/widgets/sticky_bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _conflict = ApiException(
  statusCode: 409,
  errorCode: 'CONFLICT',
  message: 'Insufficient stock',
);

CartItem _item({
  String id = 'ci-1',
  int quantity = 2,
  int stock = 3,
  bool available = true,
  String size = 'M',
}) => CartItem(
  id: id,
  productId: 101,
  variantId: 'var-$id',
  title: 'STRUCTURED WOOL BLAZER',
  brand: 'MA Atelier',
  price: 120.0,
  originalPrice: 120.0,
  color: 'Black',
  size: size,
  quantity: quantity,
  availableStock: stock,
  available: available,
  imageUrl: '',
);

void main() {
  late FakeAppHarness harness;

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    List<CartItem>? items,
    void Function(FakeAppHarness harness)? configure,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    harness = buildFakeAppHarness(
      signedIn: true,
      initialCartItems: items ?? [_item()],
      initialAddresses: [
        UserAddress(
          id: 'addr-1',
          label: 'Home',
          recipientName: 'Chan Lina',
          phone: '+85512345678',
          street: '12 Norodom Blvd',
          city: 'Phnom Penh',
          country: 'Cambodia',
          isDefault: true,
        ),
      ],
    );
    configure?.call(harness);
    await harness.dependencies.cartController.loadCart(refresh: true);
    await harness.dependencies.addressController.loadAddresses(refresh: true);
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  final minus = find.byTooltip('Decrease quantity');
  final plus = find.byTooltip('Increase quantity');

  Finder buttonStartingWith(String text) => find.ancestor(
    of: find.textContaining(text),
    matching: find.byType(AppButton),
  );

  bool isEnabled(WidgetTester tester, Finder iconButton) =>
      tester
          .widget<IconButton>(
            find.ancestor(of: iconButton, matching: find.byType(IconButton)),
          )
          .onPressed !=
      null;

  int quantity() => harness.cartRepo.items.first.quantity;

  group('Bag quantity', () {
    testWidgets('changes with one tap and stops at the limits', (tester) async {
      await pump(tester, const ShoppingBagScreen());
      expect(tester.getSize(minus).shortestSide, greaterThanOrEqualTo(44));
      expect(tester.getSize(plus).shortestSide, greaterThanOrEqualTo(44));

      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(quantity(), 3);
      expect(isEnabled(tester, plus), isFalse);

      // A tap on the disabled button must not open the product behind it.
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailScreen), findsNothing);

      await tester.tap(minus);
      await tester.pumpAndSettle();
      await tester.tap(minus);
      await tester.pumpAndSettle();
      expect(quantity(), 1);
      expect(isEnabled(tester, minus), isFalse);
    });

    testWidgets('fast taps all count, one request at a time; checkout waits', (
      tester,
    ) async {
      await pump(
        tester,
        const ShoppingBagScreen(),
        items: [_item(quantity: 1)],
      );
      final gate = harness.cartRepo.updateItemGate = Completer<void>();

      await tester.tap(plus);
      await tester.pump();
      await tester.tap(plus);
      await tester.pump();
      expect(harness.cartRepo.updateItemCalls, 1);
      expect(
        tester.widgetList<AppButton>(find.byType(AppButton)).last.isLoading,
        isTrue,
      );

      // The screen is ahead of the server.
      expect(find.text('3'), findsOneWidget);
      expect(quantity(), 1);

      gate.complete();
      await tester.pumpAndSettle();
      expect(quantity(), 3);
      expect(harness.cartRepo.items.single.quantity, 3);
      expect(harness.cartRepo.updateItemCalls, 2);
      expect(buttonStartingWith('Proceed to checkout'), findsOneWidget);
    });

    testWidgets('too many in the bag can drop to what is in stock', (
      tester,
    ) async {
      await pump(
        tester,
        const ShoppingBagScreen(),
        items: [_item(quantity: 5, stock: 2, available: false)],
      );
      expect(isEnabled(tester, plus), isFalse);
      await tester.tap(minus);
      await tester.pumpAndSettle();
      expect(quantity(), 2);
    });

    testWidgets('recovers when stock dropped after the bag loaded', (
      tester,
    ) async {
      await pump(
        tester,
        const ShoppingBagScreen(),
        items: [_item(quantity: 3, stock: 5)],
      );
      harness.cartRepo.items[0] = _item(
        quantity: 3,
        stock: 1,
        available: false,
      );
      harness.cartRepo.updateItemError = _conflict;

      await tester.tap(minus);
      await tester.pumpAndSettle();
      expect(find.text('Insufficient stock'), findsOneWidget);
      expect(find.text('Only 1 in stock'), findsOneWidget);

      harness.cartRepo.updateItemError = null;
      await tester.tap(minus);
      await tester.pumpAndSettle();
      expect(quantity(), 1);
    });

    testWidgets('cannot change for an item that is out of stock', (
      tester,
    ) async {
      await pump(
        tester,
        const ShoppingBagScreen(),
        items: [_item(stock: 0, available: false)],
      );
      expect(isEnabled(tester, minus), isFalse);
      expect(isEnabled(tester, plus), isFalse);
    });
  });

  group('Bag', () {
    testWidgets('tapping an item opens its product', (tester) async {
      await pump(tester, const ShoppingBagScreen());
      await tester.tap(find.text('STRUCTURED WOOL BLAZER'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ProductDetailScreen>(find.byType(ProductDetailScreen))
            .product
            .id,
        101,
      );
    });

    testWidgets('the product opens on the size that is in the bag', (
      tester,
    ) async {
      // The product page would otherwise pick M, the first size in stock.
      await pump(tester, const ShoppingBagScreen(), items: [_item(size: 'S')]);
      await tester.tap(find.text('STRUCTURED WOOL BLAZER'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ProductSizeSelector>(find.byType(ProductSizeSelector))
            .selectedSize,
        'S',
      );
    });

    testWidgets('the bar floats on the tab and docks on pushed screens', (
      tester,
    ) async {
      bool floats() =>
          tester.widget<StickyBottomBar>(find.byType(StickyBottomBar)).floating;

      await pump(tester, const ShoppingBagScreen(showBackButton: false));
      expect(floats(), isTrue);
      final slab = find.descendant(
        of: find.byType(StickyBottomBar),
        matching: find.byType(AtelierGlassSurface),
      );
      expect(slab, findsNothing);
      await pump(tester, const ShoppingBagScreen());
      expect(floats(), isFalse);
      await pump(tester, const CheckoutScreen());
      expect(floats(), isFalse);
      expect(
        find.descendant(
          of: find.byType(StickyBottomBar),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
    });

    testWidgets('the promo field stays above the dock with the keyboard open', (
      tester,
    ) async {
      await pump(
        tester,
        const MainNavScreen(),
        items: [for (var i = 0; i < 6; i++) _item(id: 'ci-$i')],
      );
      await tester.tap(find.byTooltip('Bag'));
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byType(BagPromoCodeInput),
        matching: find.byType(TextField),
      );
      final button = find.descendant(
        of: find.byType(StickyBottomBar),
        matching: find.byType(AppButton),
      );
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      // Low on the screen, where the keyboard would cover it.
      final position = Scrollable.of(tester.element(field)).position;
      position.jumpTo(
        position.pixels -
            (tester.getRect(button).top - tester.getRect(field).bottom - 8),
      );
      await tester.pumpAndSettle();
      await tester.showKeyboard(field);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();

      expect(
        tester.getRect(field).bottom,
        lessThanOrEqualTo(tester.getRect(button).top),
      );
    });

    testWidgets('checkout button stays above the nav bar without scrolling', (
      tester,
    ) async {
      await pump(
        tester,
        const MainNavScreen(),
        items: [for (var i = 0; i < 6; i++) _item(id: 'ci-$i')],
      );
      await tester.tap(find.byTooltip('Bag'));
      await tester.pumpAndSettle();

      final button = buttonStartingWith('Proceed to checkout').hitTestable();
      expect(button, findsOneWidget);
      expect(
        tester.getRect(button).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(GlassFloatingNavBar)).top),
      );
    });

    testWidgets('an unavailable selected item blocks checkout and says why', (
      tester,
    ) async {
      await pump(
        tester,
        const ShoppingBagScreen(),
        items: [
          _item(),
          _item(id: 'ci-2', stock: 0, available: false),
        ],
      );
      AppButton button() =>
          tester.widget<AppButton>(buttonStartingWith('Proceed to checkout'));
      expect(button().onPressed, isNull);
      expect(find.textContaining('selected items are unavailable'), findsOne);

      await harness.dependencies.cartController.toggleItemSelection(
        'ci-2',
        false,
      );
      await tester.pumpAndSettle();
      expect(button().onPressed, isNotNull);
      expect(
        find.textContaining('selected items are unavailable'),
        findsNothing,
      );
      expect(find.byType(BagItemCard), findsNWidgets(2));
    });

    testWidgets('checks the promo again when the cart changes', (tester) async {
      await pump(
        tester,
        const ShoppingBagScreen(),
        items: [for (var i = 1; i < 7; i++) _item(id: 'ci-$i')],
      );
      final cart = harness.dependencies.cartController;
      await cart.validatePromo('VIP10');
      await tester.pumpAndSettle();

      await tester.tap(plus.first);
      await tester.pumpAndSettle();
      expect(cart.appliedPromo?.evaluatedSubtotal, cart.estimatedSubtotal);

      // Kept while nothing is selected.
      await cart.selectAll(false);
      await tester.pumpAndSettle();
      expect(cart.appliedPromo, isNull);
      await cart.selectAll(true);
      await tester.pumpAndSettle();
      expect(cart.appliedPromo?.code, 'VIP10');

      harness.promotionRepo.rejection = 'Spend \$2000 to use this code.';
      await tester.tap(minus.first);
      await tester.pumpAndSettle();
      expect(cart.appliedPromo, isNull);
      // Next to the checkout button, as the promo field is off screen.
      expect(
        find
            .text('Promo code removed. Spend \$2000 to use this code.')
            .hitTestable(),
        findsOneWidget,
      );

      for (var i = 1; i < 7; i++) {
        await cart.removeItem('ci-$i');
      }
      expect(cart.promoFeedbackMessage, isNull);
    });
  });

  group('Bag', () {
    testWidgets('loads with placeholder rows, not a spinner', (tester) async {
      final harness = buildFakeAppHarness(signedIn: true);
      harness.cartRepo.loadGate = Completer<void>();
      harness.dependencies.cartController.loadCart(refresh: true);
      await tester.pumpWidget(
        AppScope(
          dependencies: harness.dependencies,
          child: const MaterialApp(home: ShoppingBagScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(AppWireframe), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      harness.cartRepo.loadGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(AppWireframe), findsNothing);
    });

    testWidgets('a check marks free shipping only once it is reached', (
      tester,
    ) async {
      for (final subtotal in [50.0, 100.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BagOrderSummary(
                subtotal: subtotal,
                shippingFee: 0,
                discountAmount: 0,
                total: subtotal,
                freeShippingThreshold: 100,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byIcon(Icons.check_circle),
          subtotal == 100 ? findsOneWidget : findsNothing,
        );
      }
    });
  });

  group('Checkout', () {
    testWidgets('starts with items, promo and notes closed', (tester) async {
      await pump(tester, const CheckoutScreen());
      expect(find.text('Confirmed'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('STRUCTURED WOOL BLAZER'), findsNothing);

      final items = find.textContaining('Order items (');
      await tester.ensureVisible(items);
      await tester.tap(items);
      await tester.pumpAndSettle();
      expect(find.text('STRUCTURED WOOL BLAZER'), findsOneWidget);

      final notes = find.text('Order notes (optional)');
      await tester.ensureVisible(notes);
      await tester.tap(notes);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Leave at the door');
      await tester.tap(notes);
      await tester.pumpAndSettle();
      expect(find.text('Added'), findsOneWidget);
    });

    testWidgets('cannot be left while the order is being placed', (
      tester,
    ) async {
      final gate = Completer<void>();
      await pump(
        tester,
        const ShoppingBagScreen(),
        configure: (h) => h.checkoutRepo.placeOrderGate = gate,
      );
      await tester.tap(buttonStartingWith('Proceed to checkout'));
      await tester.pumpAndSettle();
      await tester.tap(buttonStartingWith('Place order'));
      await tester.pump();

      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CheckoutScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CheckoutScreen), findsOneWidget);

      gate.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(KhqrPaymentScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    test('the bag is refreshed even if checkout closed first', () async {
      final h = buildFakeAppHarness(
        signedIn: true,
        initialCartItems: [_item()],
      );
      final gate = h.checkoutRepo.placeOrderGate = Completer<void>();
      final cart = h.dependencies.cartController;
      await cart.loadCart(refresh: true);
      expect(cart.items, isNotEmpty);

      final checkout = h.dependencies.createCheckoutController();
      final placing = checkout.placeOrder(shippingAddressId: 'addr-1');
      checkout.dispose();
      gate.complete();
      await placing;
      await pumpEventQueue();
      expect(cart.items, isEmpty);
    });

    testWidgets('PLACE ORDER is visible without scrolling', (tester) async {
      await pump(
        tester,
        const CheckoutScreen(),
        items: [for (var i = 0; i < 6; i++) _item(id: 'ci-$i')],
      );
      final button = buttonStartingWith('Place order ·').hitTestable();
      expect(button, findsOneWidget);
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(844 - 34));
      // The bar is painted down to the screen edge.
      expect(tester.getRect(find.byType(StickyBottomBar)).bottom, 844);
      expect(find.text('Payment method'), findsOneWidget);
      expect(find.text('Bakong KHQR'), findsOneWidget);
      expect(find.text('BACK TO SHOPPING BAG'), findsNothing);
    });

    const khqrOff = PaymentMethodOption(
      method: PaymentMethod.bakongKhqr,
      enabled: false,
      unavailableReason: 'Bakong is temporarily unavailable.',
    );
    const cash = PaymentMethodOption(
      method: PaymentMethod.cashOnDelivery,
      isDefault: true,
    );

    PaymentMethod? selected(WidgetTester tester) => tester
        .widget<RadioGroup<PaymentMethod>>(
          find.byType(RadioGroup<PaymentMethod>),
        )
        .groupValue;

    testWidgets('shows both methods and explains the unavailable one', (
      tester,
    ) async {
      await pump(
        tester,
        const CheckoutScreen(),
        configure: (h) => h.checkoutRepo.paymentMethods = const [khqrOff, cash],
      );
      expect(find.text('Cash on delivery'), findsOneWidget);
      expect(
        find.text('Pay \$240.00 in cash when your order arrives.'),
        findsOneWidget,
      );
      expect(find.text('Bakong is temporarily unavailable.'), findsOneWidget);
      expect(find.textContaining('7 days from delivery.'), findsOneWidget);
      expect(find.textContaining('payment confirmation'), findsNothing);

      await tester.tap(find.text('Bakong KHQR'));
      await tester.pumpAndSettle();
      expect(selected(tester), PaymentMethod.cashOnDelivery);
    });

    testWidgets('tapping a method selects it', (tester) async {
      await pump(
        tester,
        const CheckoutScreen(),
        configure: (h) => h.checkoutRepo.paymentMethods = const [
          PaymentMethodOption(method: PaymentMethod.bakongKhqr),
          cash,
        ],
      );
      expect(selected(tester), PaymentMethod.cashOnDelivery);
      await tester.tap(find.text('Bakong KHQR'));
      await tester.pumpAndSettle();
      expect(selected(tester), PaymentMethod.bakongKhqr);
      expect(find.textContaining('7 days from payment.'), findsOneWidget);
    });

    testWidgets('an older backend shows KHQR only', (tester) async {
      await pump(tester, const CheckoutScreen());
      expect(find.text('Cash on delivery'), findsNothing);
      expect(
        find.text('You get a QR code to scan after placing the order.'),
        findsOneWidget,
      );
    });

    testWidgets('no method left blocks the order', (tester) async {
      await pump(
        tester,
        const CheckoutScreen(),
        configure: (h) => h.checkoutRepo.paymentMethods = const [
          khqrOff,
          PaymentMethodOption(
            method: PaymentMethod.cashOnDelivery,
            enabled: false,
          ),
        ],
      );
      expect(find.text('Not available right now.'), findsOneWidget);
      final button = buttonStartingWith('Choose a payment method');
      expect(tester.widget<AppButton>(button).onPressed, isNull);
    });

    Future<double> errorTop(
      WidgetTester tester,
      int statusCode,
      String message,
    ) async {
      await pump(
        tester,
        const CheckoutScreen(initialPromoCode: 'OLD'),
        configure: (h) => h.checkoutRepo.previewError = ApiException(
          statusCode: statusCode,
          errorCode: 'ERROR',
          message: message,
        ),
      );
      expect(find.text(message), findsOneWidget);
      return tester.getTopLeft(find.text(message)).dy;
    }

    testWidgets('a promo error shows right under the promo field', (
      tester,
    ) async {
      final top = await errorTop(tester, 400, 'Promotion code has expired.');
      expect(top, greaterThan(tester.getTopLeft(find.text('Promo code')).dy));
      expect(
        top,
        lessThan(tester.getTopLeft(find.text('Order notes (optional)')).dy),
      );
    });

    testWidgets('a stock error is not blamed on the promo', (tester) async {
      final top = await errorTop(tester, 409, 'Insufficient stock');
      expect(
        top,
        greaterThan(tester.getTopLeft(find.text('Order notes (optional)')).dy),
      );
    });

    testWidgets('addresses that fail to load can be retried', (tester) async {
      await pump(
        tester,
        const CheckoutScreen(),
        configure: (h) => h.addressRepo.loadError = const ApiException(
          statusCode: 503,
          errorCode: 'ERROR',
          message: 'Service unavailable',
        ),
      );
      expect(find.text('No shipping address selected'), findsNothing);
      expect(find.text('Unable to load your addresses.'), findsOneWidget);

      harness.addressRepo.loadError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load your addresses.'), findsNothing);
      expect(find.text('Change'), findsOneWidget);
    });

    testWidgets('a server error is not blamed on the promo', (tester) async {
      final top = await errorTop(tester, 503, 'Service unavailable');
      expect(
        top,
        greaterThan(tester.getTopLeft(find.text('Order notes (optional)')).dy),
      );
      expect(find.text('Retry preview').hitTestable(), findsOneWidget);
    });

    testWidgets('a failed order explains itself above the button', (
      tester,
    ) async {
      await pump(tester, const CheckoutScreen());
      harness.checkoutRepo.previewError = _conflict;
      harness.cartRepo.items[0] = _item(stock: 1, available: false);
      final button = buttonStartingWith('Place order ·');
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('Insufficient stock').hitTestable(), findsOneWidget);
      expect(button.hitTestable(), findsOneWidget);
      // The bag behind it learns about the new stock.
      expect(
        harness.dependencies.cartController.cart.hasUnavailableSelectedItem,
        isTrue,
      );

      harness.checkoutRepo.previewError = null;
      await tester.tap(find.text('Refresh preview'));
      await tester.pumpAndSettle();
      expect(find.text('Insufficient stock'), findsNothing);
    });

    testWidgets('cannot order at an old total when the preview fails', (
      tester,
    ) async {
      await pump(tester, const CheckoutScreen(initialPromoCode: 'VIP10'));
      AppButton button() =>
          tester.widget<AppButton>(buttonStartingWith('Place order ·'));
      expect(button().onPressed, isNotNull);

      harness.checkoutRepo.previewError = const ApiException(
        statusCode: 503,
        errorCode: 'ERROR',
        message: 'Service unavailable',
      );
      await tester.tap(find.byTooltip('Remove promo'));
      await tester.pumpAndSettle();
      expect(button().onPressed, isNull);

      harness.checkoutRepo.previewError = null;
      await tester.tap(find.text('Retry preview').hitTestable());
      await tester.pumpAndSettle();
      expect(button().onPressed, isNotNull);
    });
  });

  testWidgets('the summary lists a discount only when there is one', (
    tester,
  ) async {
    Future<void> pumpSummary(double discount) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BagOrderSummary(
            subtotal: 120,
            shippingFee: 0,
            discountAmount: discount,
            total: 120 - discount,
            freeShippingThreshold: 0,
          ),
        ),
      ),
    );
    await pumpSummary(0);
    expect(find.text('Discount'), findsNothing);
    await pumpSummary(20);
    expect(find.text(r'-$20.00'), findsOneWidget);
  });

  testWidgets('the step line runs through the middle of its icons', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CheckoutStepHeader())),
    );
    expect(
      tester.getCenter(find.byType(Divider).first).dy,
      tester.getCenter(find.byIcon(Icons.check_circle)).dy,
    );
  });
}
