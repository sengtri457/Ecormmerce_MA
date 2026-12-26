import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/payment/cash_order_placed_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/cash_due_slip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

CheckoutOrder _placed({double? exchangeRate = 4100}) => CheckoutOrder(
  orderId: 'ord-cod-1',
  orderNumber: 'MA-COD-1',
  status: 'PROCESSING',
  paymentMethod: 'CASH_ON_DELIVERY',
  exchangeRate: exchangeRate,
  subtotal: 84.5,
  shippingFee: 0,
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
  subtotal: 84.5,
  shippingFee: 0,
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
          (w) => w is AppButton && w.text.startsWith('PLACE ORDER'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CashOrderPlacedScreen), findsOneWidget);
      expect(find.byType(KhqrPaymentScreen), findsNothing);
    });

    testWidgets('shows the cash to have ready and what happens next', (
      tester,
    ) async {
      await pump(tester, CashOrderPlacedScreen(order: _placed()));
      for (final text in [
        'Pay when it arrives',
        'Cash to have ready',
        r'$84.50',
        'About 346,500 riel',
        'Order MA-COD-1',
        'Estimated ship date: 2026-12-29',
        'Sokha Vannak, +855 12 345 678',
        'No. 42, Preah Norodom Blvd, Phnom Penh, Cambodia',
        r'Hand over $84.50 when it arrives.',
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
      await tester.scrollUntilVisible(find.text('VIEW ORDER DETAILS'), 200);
      await tester.tap(find.text('VIEW ORDER DETAILS'));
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

    testWidgets('a cash order being prepared shows the slip', (tester) async {
      await openOrder(tester, OrderStatus.processing);
      expect(find.byType(CashDueSlip), findsOneWidget);
      expect(find.text('CANCEL ORDER'), findsOneWidget);
      expect(find.text('PAY NOW'), findsNothing);
      expect(find.text('REQUEST REFUND'), findsNothing);
    });

    testWidgets('a delivered cash order has no slip and can be refunded', (
      tester,
    ) async {
      await openOrder(tester, OrderStatus.delivered);
      expect(find.byType(CashDueSlip), findsNothing);
      expect(find.text('Transaction ID'), findsNothing);
      expect(find.text('REQUEST REFUND'), findsOneWidget);
      expect(find.textContaining('7 days of delivery'), findsOneWidget);
      expect(find.textContaining('payment confirmation'), findsNothing);

      await tester.tap(find.text('REQUEST REFUND'));
      await tester.pumpAndSettle();
      expect(find.textContaining('7 days of delivery'), findsOneWidget);
      expect(find.textContaining('payment confirmation'), findsNothing);
    });

    testWidgets('cancelling a cash order does not mention paying', (
      tester,
    ) async {
      await openOrder(tester, OrderStatus.processing);
      await tester.ensureVisible(find.text('CANCEL ORDER'));
      await tester.tap(find.text('CANCEL ORDER'));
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
