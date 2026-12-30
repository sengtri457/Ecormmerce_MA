import 'dart:typed_data';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/receipt_screen.dart';
import 'package:ecormmerce_ma/screens/payment/cash_order_placed_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _cashShop = PublicStoreSettings(
  availablePaymentMethods: [
    PaymentMethodOption(method: PaymentMethod.bakongKhqr, isDefault: true),
    PaymentMethodOption(method: PaymentMethod.cashOnDelivery),
  ],
);

OrderDetail _order(
  OrderStatus status, {
  PaymentMethod method = PaymentMethod.bakongKhqr,
}) => OrderDetail(
  orderId: 'o-1',
  orderNumber: 'MA-0001',
  status: status,
  paymentMethod: method.apiValue,
  paymentTransactionId: 'tx-9',
  items: const [
    CheckoutItemSnapshot(
      variantId: 'v-1',
      productId: 1,
      sku: 'v-1',
      title: 'Linen shirt',
      brand: 'Brand',
      colorName: 'Black',
      size: 'M',
      unitPrice: 50,
      quantity: 2,
      lineTotal: 100,
    ),
  ],
  subtotal: 100,
  shippingFee: 2.5,
  discountAmount: 0,
  totalAmount: 102.5,
  statusHistory: [
    OrderStatusHistoryEntry(
      id: 'h-1',
      toStatus: 'PAID',
      changedAt: DateTime(2026, 12, 20, 9),
    ),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  FakeAppHarness harness,
  Widget screen, {
  bool settle = true,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await harness.dependencies.storefrontController.bootstrap();
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: screen),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  FakeAppHarness withOrder(
    OrderDetail order, {
    PublicStoreSettings settings = _cashShop,
  }) =>
      buildFakeAppHarness(signedIn: true, settings: settings)
        ..orderRepo.putOrder(order);

  group('Pay in cash instead', () {
    final unpaid = _order(OrderStatus.paymentPending);

    testWidgets('on the QR page opens the cash confirmation', (tester) async {
      await _pump(
        tester,
        withOrder(unpaid),
        KhqrPaymentScreen(order: unpaid.toCheckoutOrder()),
        settle: false,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await _tap(tester, 'Pay in cash instead');
      expect(find.textContaining(r'$102.50'), findsWidgets);
      await _tap(tester, 'Pay in cash');
      await tester.pumpAndSettle();
      expect(find.byType(CashOrderPlacedScreen), findsOneWidget);
      expect(find.byType(KhqrPaymentScreen), findsNothing);
    });

    testWidgets('in the order says so when the QR was already paid', (
      tester,
    ) async {
      final harness = withOrder(unpaid)..orderRepo.paidBeforeSwitch = true;
      await _pump(tester, harness, const OrderDetailScreen(orderId: 'o-1'));
      await _tap(tester, 'Pay in cash instead');
      await _tap(tester, 'Pay in cash');
      await tester.pumpAndSettle();
      expect(
        find.text('Your QR payment arrived, so this order is already paid.'),
        findsOneWidget,
      );
      expect(find.text('Pay now'), findsNothing);
    });

    testWidgets('is hidden when the shop does not take cash', (tester) async {
      await _pump(
        tester,
        withOrder(unpaid, settings: const PublicStoreSettings()),
        const OrderDetailScreen(orderId: 'o-1'),
      );
      expect(find.text('Pay now'), findsOneWidget);
      expect(find.text('Pay in cash instead'), findsNothing);
    });
  });

  group('Receipt', () {
    testWidgets('opens from a paid order and can be saved', (tester) async {
      await _pump(
        tester,
        withOrder(_order(OrderStatus.paid)),
        const OrderDetailScreen(orderId: 'o-1'),
      );
      await _tap(tester, 'View receipt');
      await tester.pumpAndSettle();
      expect(find.byType(ReceiptScreen), findsOneWidget);
      expect(find.text('2 x Linen shirt, Black, Size M'), findsOneWidget);
      expect(find.text('tx-9'), findsOneWidget);
      expect(find.text(r'$102.50'), findsOneWidget);
      expect(find.text('Paid on'), findsOneWidget);
    });

    testWidgets('is saved as a picture', (tester) async {
      Uint8List? saved;
      await _pump(
        tester,
        withOrder(_order(OrderStatus.paid)),
        ReceiptScreen(
          order: _order(OrderStatus.paid),
          onSaveImage: (bytes, {required name}) async {
            expect(name, 'receipt-MA-0001');
            saved = bytes;
            return true;
          },
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Save as image'));
        for (var i = 0; i < 50 && saved == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
      });
      await tester.pump();
      expect(saved!.sublist(1, 4), 'PNG'.codeUnits);
      expect(find.text('Receipt saved as an image.'), findsOneWidget);
    });

    test('needs money to have arrived', () {
      const cash = PaymentMethod.cashOnDelivery;
      expect(_order(OrderStatus.paymentPending).hasReceipt, isFalse);
      expect(_order(OrderStatus.cancelled).hasReceipt, isFalse);
      expect(_order(OrderStatus.processing).hasReceipt, isTrue);
      expect(_order(OrderStatus.processing, method: cash).hasReceipt, isFalse);
      expect(_order(OrderStatus.delivered, method: cash).hasReceipt, isTrue);
    });
  });

  testWidgets('colors and stock can be filtered and removed', (tester) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const ProductListScreen());
    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();
    for (final label in ['Ivory', 'In stock only']) {
      final chip = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pump();
    }
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(
      harness.catalogRepo.lastQuery!.toQueryParameters(),
      allOf(containsPair('colors', ['Ivory']), containsPair('inStock', true)),
    );

    await tester.tap(find.byTooltip('Remove Ivory'));
    await tester.pumpAndSettle();
    expect(harness.catalogRepo.lastQuery!.colors, isEmpty);
    expect(harness.catalogRepo.lastQuery!.inStock, isTrue);
  });

  testWidgets('deleting the account signs out, or says why it cannot', (
    tester,
  ) async {
    final harness = buildFakeAppHarness(signedIn: true);
    final auth = harness.dependencies.authController;
    harness.userRepo.deleteRefusal = 'You still have an order in progress.';
    await _pump(tester, harness, const UserProfileScreen());
    await _tap(tester, 'Delete account');
    await _tap(tester, 'Delete account');
    expect(find.text('You still have an order in progress.'), findsOneWidget);
    expect(auth.isLoggedIn, isTrue);

    harness.userRepo.deleteRefusal = null;
    await _tap(tester, 'Delete account');
    await tester.pumpAndSettle();
    expect(harness.userRepo.deleted, isTrue);
    expect(auth.isLoggedIn, isFalse);
    expect(find.text('Your account was deleted.'), findsOneWidget);
  });
}
