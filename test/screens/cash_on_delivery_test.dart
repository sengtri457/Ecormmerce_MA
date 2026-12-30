import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/orders/widgets/order_overview.dart';
import 'package:ecormmerce_ma/screens/payment/cash_order_placed_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _blazer = CheckoutItemSnapshot(
  variantId: 'var-1',
  productId: 101,
  sku: 'SKU-1',
  title: 'Structured Wool Blazer',
  brand: 'MA Atelier',
  colorName: 'Black',
  size: 'M',
  unitPrice: 82,
  quantity: 1,
  lineTotal: 82,
);

CheckoutOrder _placed({double? exchangeRate = 4100}) => CheckoutOrder(
  orderId: 'ord-cod-1',
  orderNumber: 'MA-COD-1',
  status: 'PROCESSING',
  paymentMethod: 'CASH_ON_DELIVERY',
  exchangeRate: exchangeRate,
  items: const [_blazer],
  subtotal: 82,
  shippingFee: 2.5,
  discountAmount: 0,
  totalAmount: 84.5,
  estimatedShipDate: '2026-12-29',
  shippingAddress: const ShippingAddressSnapshot(
    recipientName: 'Sokha Vannak',
    recipientPhone: '+855 12 345 678',
    street: 'No. 42, Preah Norodom Blvd',
    city: 'Phnom Penh',
    country: 'Cambodia',
  ),
);

OrderDetail _order(OrderStatus status) => OrderDetail(
  orderId: 'ord-cod-1',
  orderNumber: 'MA-COD-1',
  status: status,
  paymentMethod: 'CASH_ON_DELIVERY',
  paymentTransactionId: 'COD-MA-COD-1',
  exchangeRate: 4100,
  items: const [_blazer],
  deliveredAt: status == OrderStatus.delivered ? DateTime(2026, 12, 28) : null,
  subtotal: 82,
  shippingFee: 2.5,
  discountAmount: 0,
  totalAmount: 84.5,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    FakeAppHarness? harness,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = harness ?? buildFakeAppHarness(signedIn: true);
    await h.dependencies.cartController.loadCart(refresh: true);
    await h.dependencies.addressController.loadAddresses(refresh: true);
    await tester.pumpWidget(
      AppScope(
        dependencies: h.dependencies,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Order placed', () {
    testWidgets('a cash order opens the order placed screen, not KHQR', (
      tester,
    ) async {
      final harness = buildFakeAppHarness(
        signedIn: true,
        initialCartItems: [
          CartItem(
            id: 'ci-1',
            productId: 101,
            variantId: 'var-1',
            title: 'STRUCTURED WOOL BLAZER',
            brand: 'MA Atelier',
            price: 84.5,
            originalPrice: 84.5,
            color: 'Black',
            size: 'M',
            quantity: 1,
            availableStock: 3,
            available: true,
            imageUrl: '',
          ),
        ],
        initialAddresses: [
          UserAddress(
            id: 'addr-1',
            label: 'Home',
            recipientName: 'Sokha Vannak',
            phone: '+85512345678',
            street: 'No. 42, Preah Norodom Blvd',
            city: 'Phnom Penh',
            country: 'Cambodia',
            isDefault: true,
          ),
        ],
      );
      harness.checkoutRepo.paymentMethods = const [
        PaymentMethodOption(
          method: PaymentMethod.cashOnDelivery,
          isDefault: true,
        ),
        PaymentMethodOption(method: PaymentMethod.bakongKhqr),
      ];
      await pump(tester, const CheckoutScreen(), harness: harness);

      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is AppButton && w.text.startsWith('Place order'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CashOrderPlacedScreen), findsOneWidget);
      expect(find.byType(KhqrPaymentScreen), findsNothing);
    });

    testWidgets('shows the cash to have ready, the items and the address', (
      tester,
    ) async {
      await pump(tester, CashOrderPlacedScreen(order: _placed()));
      for (final text in [
        'Pay when it arrives',
        'To pay in cash',
        // Once: the amount used to be repeated further down.
        r'$84.50',
        'About 346,500 riel',
        'MA-COD-1',
        '1 item',
        'Structured Wool Blazer',
        'Dec 29, 2026',
        'Sokha Vannak, +855 12 345 678',
        'No. 42, Preah Norodom Blvd, Phnom Penh, Cambodia',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('without a rate the riel line is hidden', (tester) async {
      await pump(
        tester,
        CashOrderPlacedScreen(order: _placed(exchangeRate: null)),
      );
      expect(find.textContaining('riel'), findsNothing);
    });

    testWidgets('VIEW ORDER DETAILS opens the order', (tester) async {
      await pump(tester, CashOrderPlacedScreen(order: _placed()));
      await tester.scrollUntilVisible(find.text('View order details'), 200);
      await tester.tap(find.text('View order details'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      // The order can be cancelled there, so Back must not ask for cash again.
      expect(
        find.byType(CashOrderPlacedScreen, skipOffstage: false),
        findsNothing,
      );
    });
  });

  group('Order details and history', () {
    Future<void> openOrder(
      WidgetTester tester,
      OrderStatus status, [
      Widget screen = const OrderDetailScreen(orderId: 'ord-cod-1'),
    ]) => pump(
      tester,
      screen,
      harness: buildFakeAppHarness(
        signedIn: true,
        initialOrders: [_order(status)],
      ),
    );

    testWidgets('a cash order being prepared shows the cash to pay, once', (
      tester,
    ) async {
      await openOrder(tester, OrderStatus.processing);
      expect(find.text("We're preparing your order"), findsOneWidget);
      expect(find.byType(OrderProgressBar), findsOneWidget);
      expect(find.text('To pay in cash'), findsOneWidget);
      expect(find.text(r'$84.50'), findsOneWidget);
      expect(find.text('About 346,500 riel'), findsOneWidget);
      // Lined up on the right edge.
      expect(
        tester.getTopRight(find.text(r'$84.50')).dx,
        tester.getTopRight(find.text('About 346,500 riel')).dx,
      );
      expect(find.text('Cancel order'), findsOneWidget);
      expect(find.text('Pay now'), findsNothing);
      expect(find.text('Request refund'), findsNothing);
      // Cancelling is the last thing on the page, below what was ordered.
      expect(
        tester.getTopLeft(find.text('Cancel order')).dy,
        greaterThan(tester.getTopLeft(find.text('Continue shopping')).dy),
      );
    });

    testWidgets('a cancelled cash order asks for no money', (tester) async {
      await openOrder(tester, OrderStatus.cancelled);
      expect(find.text('Order cancelled'), findsOneWidget);
      expect(find.byType(OrderProgressBar), findsNothing);
      expect(find.textContaining('in cash'), findsNothing);
      expect(find.textContaining('riel'), findsNothing);
      expect(find.text('Total'), findsOneWidget);
    });

    testWidgets('a delivered cash order is paid and can be refunded', (
      tester,
    ) async {
      await openOrder(tester, OrderStatus.delivered);
      expect(find.text('Paid in cash'), findsOneWidget);
      expect(find.text('To pay in cash'), findsNothing);
      expect(find.text('Arrived on Dec 28, 2026'), findsOneWidget);
      expect(find.textContaining('riel'), findsNothing);
      expect(find.text('Transaction ID'), findsNothing);
      expect(find.text('Request refund'), findsOneWidget);
      expect(find.textContaining('7 days of delivery'), findsOneWidget);
      expect(find.textContaining('payment confirmation'), findsNothing);

      await tester.ensureVisible(find.text('Request refund'));
      await tester.tap(find.text('Request refund'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7 days of delivery'), findsOneWidget);
      expect(find.textContaining('payment confirmation'), findsNothing);
    });

    testWidgets('cancelling a cash order does not mention paying', (
      tester,
    ) async {
      await openOrder(tester, OrderStatus.processing);
      await tester.ensureVisible(find.text('Cancel order').last);
      await tester.tap(find.text('Cancel order').last);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Cancel order MA-COD-1? You have not paid anything, so there is nothing to refund.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('history says how a cash order is paid', (tester) async {
      const chip = r'Pay $84.50 in cash on delivery';
      await openOrder(
        tester,
        OrderStatus.processing,
        const OrderHistoryScreen(),
      );
      expect(find.text(chip), findsOneWidget);
      expect(find.text("We're preparing your order"), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await openOrder(
        tester,
        OrderStatus.delivered,
        const OrderHistoryScreen(),
      );
      expect(find.textContaining('MA-COD-1'), findsOneWidget);
      expect(find.text(chip), findsNothing);
    });
  });
}
