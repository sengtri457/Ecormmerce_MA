import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/bag/widgets/bag_item_card.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _reapply = 'Cart changed — please re-apply promo code';

CartItem _item({
  String id = 'ci-1',
  int quantity = 2,
  int stock = 3,
  bool available = true,
}) => CartItem(
  id: id,
  productId: 101,
  variantId: 'var-$id',
  title: 'STRUCTURED WOOL BLAZER',
  brand: 'MA Atelier',
  price: 120.0,
  originalPrice: 120.0,
  color: 'Black',
  size: 'M',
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

    testWidgets('a second tap waits for the first; checkout waits too', (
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

      gate.complete();
      await tester.pumpAndSettle();
      expect(quantity(), 2);
      expect(buttonStartingWith('PROCEED TO CHECKOUT'), findsOneWidget);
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

      final button = buttonStartingWith('PROCEED TO CHECKOUT').hitTestable();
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
          tester.widget<AppButton>(buttonStartingWith('PROCEED TO CHECKOUT'));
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

    testWidgets('says to re-apply the promo when the cart changes', (
      tester,
    ) async {
      await pump(tester, const ShoppingBagScreen());
      final cart = harness.dependencies.cartController;
      await cart.validatePromo('VIP10');
      await tester.pumpAndSettle();

      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(cart.appliedPromo, isNull);
      expect(find.text(_reapply), findsOneWidget);
      expect(cart.isPromoError, isTrue);

      await cart.validatePromo('VIP10');
      await cart.removeItem('ci-1');
      expect(cart.promoFeedbackMessage, isNull);
    });
  });

  group('Checkout', () {
    testWidgets('PLACE ORDER is visible without scrolling', (tester) async {
      await pump(
        tester,
        const CheckoutScreen(),
        items: [for (var i = 0; i < 6; i++) _item(id: 'ci-$i')],
      );
      final button = buttonStartingWith('PLACE ORDER •').hitTestable();
      expect(button, findsOneWidget);
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(844 - 34));
      expect(find.text('PAYMENT METHOD'), findsOneWidget);
      expect(find.text('Bakong KHQR'), findsOneWidget);
      expect(find.text('BACK TO SHOPPING BAG'), findsNothing);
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
      expect(top, greaterThan(tester.getTopLeft(find.text('PROMO CODE')).dy));
      expect(
        top,
        lessThan(tester.getTopLeft(find.text('ORDER NOTES (OPTIONAL)')).dy),
      );
    });

    testWidgets('a server error is not blamed on the promo', (tester) async {
      final top = await errorTop(tester, 503, 'Service unavailable');
      expect(
        top,
        greaterThan(tester.getTopLeft(find.text('ORDER SUMMARY')).dy),
      );
    });

    testWidgets('a failed order explains itself above the button', (
      tester,
    ) async {
      await pump(tester, const CheckoutScreen());
      harness.checkoutRepo.previewError = const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'Insufficient stock',
      );
      final button = buttonStartingWith('PLACE ORDER •');
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('Insufficient stock').hitTestable(), findsOneWidget);
      expect(find.text('REFRESH PREVIEW').hitTestable(), findsOneWidget);
      expect(button.hitTestable(), findsOneWidget);
    });
  });
}
