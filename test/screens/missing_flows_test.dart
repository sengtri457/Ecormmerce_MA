import 'dart:typed_data';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/refunds/my_refunds_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

CheckoutItemSnapshot _item(String variantId, String title) =>
    CheckoutItemSnapshot(
      variantId: variantId,
      productId: 1,
      sku: variantId,
      title: title,
      brand: 'Brand',
      colorName: 'Black',
      size: 'M',
      unitPrice: 50,
      quantity: 2,
      lineTotal: 100,
    );

OrderDetail _order(OrderStatus status) => OrderDetail(
  orderId: 'o-1',
  orderNumber: 'MA-0001',
  status: status,
  items: [_item('v-1', 'Linen shirt'), _item('v-2', 'Wool coat')],
  subtotal: 200,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 200,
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

void main() {
  FakeAppHarness withOrder(OrderStatus status) =>
      buildFakeAppHarness(signedIn: true)..orderRepo.putOrder(_order(status));

  Future<void> buyAgain(WidgetTester tester, FakeAppHarness harness) async {
    await _pump(tester, harness, const OrderDetailScreen(orderId: 'o-1'));
    await tester.tap(find.text('BUY AGAIN'));
    await tester.pumpAndSettle();
  }

  group('BUY AGAIN', () {
    testWidgets('puts the items in the bag and opens it', (tester) async {
      final harness = withOrder(OrderStatus.delivered)..cartRepo.items.clear();
      await buyAgain(tester, harness);
      expect(find.byType(ShoppingBagScreen), findsOneWidget);
      expect(
        harness.cartRepo.items.map((i) => (i.variantId, i.quantity)),
        [('v-1', 2), ('v-2', 2)],
      );
    });

    testWidgets('names what it could not add', (tester) async {
      final harness = withOrder(OrderStatus.cancelled)
        ..cartRepo.soldOutVariantIds.add('v-2');
      await buyAgain(tester, harness);
      expect(find.byType(ShoppingBagScreen), findsOneWidget);
      expect(
        find.text(
          'Not added to your bag: Wool coat. Requested quantity exceeds available stock.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('stays on the order when nothing was added', (tester) async {
      final harness = withOrder(OrderStatus.delivered)
        ..cartRepo.soldOutVariantIds.addAll(['v-1', 'v-2']);
      await buyAgain(tester, harness);
      expect(find.byType(ShoppingBagScreen), findsNothing);
      expect(find.textContaining('Linen shirt, Wool coat.'), findsOneWidget);
    });

    testWidgets('waits until the order is finished', (tester) async {
      await _pump(
        tester,
        withOrder(OrderStatus.processing),
        const OrderDetailScreen(orderId: 'o-1'),
      );
      expect(find.text('BUY AGAIN'), findsNothing);
    });
  });

  testWidgets('help in an order says which order it is about', (tester) async {
    await _pump(
      tester,
      withOrder(OrderStatus.processing),
      const OrderDetailScreen(orderId: 'o-1'),
    );
    await tester.ensureVisible(find.text('GET HELP WITH THIS ORDER'));
    await tester.tap(find.text('GET HELP WITH THIS ORDER'));
    await tester.pumpAndSettle();
    expect(find.textContaining('about order MA-0001'), findsOneWidget);

    await tester.tap(find.byTooltip('Copy Email'));
    await tester.pumpAndSettle();
    expect(find.text('Email copied.'), findsOneWidget);
  });

  testWidgets('My refunds lists the refunds and opens their order', (
    tester,
  ) async {
    final harness = withOrder(OrderStatus.delivered);
    harness.refundRepo.refundsByOrder['o-1'] = const RefundModel(
      refundId: 'r-1',
      orderId: 'o-1',
      orderNumber: 'MA-0001',
      status: RefundStatus.rejected,
      amount: 200,
      reason: 'Too small',
      reviewNote: 'The item was worn.',
    );
    await _pump(tester, harness, const MyRefundsScreen());
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('The item was worn.'), findsOneWidget);
    await tester.tap(find.text('Order MA-0001'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
  });

  testWidgets('several sizes can be filtered and removed one at a time', (
    tester,
  ) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const ProductListScreen());
    await tester.tap(find.text('FILTER'));
    await tester.pumpAndSettle();
    for (final size in ['S', 'M']) {
      final chip = find.widgetWithText(ChoiceChip, size);
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pump();
    }
    await tester.tap(find.text('APPLY FILTERS'));
    await tester.pumpAndSettle();
    expect(harness.catalogRepo.lastQuery!.sizes, ['S', 'M']);

    await tester.tap(find.byTooltip('Remove Size S'));
    await tester.pumpAndSettle();
    expect(harness.catalogRepo.lastQuery!.sizes, ['M']);
  });

  testWidgets('the payment QR can be saved as an image', (tester) async {
    Uint8List? saved;
    await _pump(
      tester,
      withOrder(OrderStatus.paymentPending),
      KhqrPaymentScreen(
        order: _order(OrderStatus.paymentPending).toCheckoutOrder(),
        onSaveImage: (bytes, {required name}) async {
          expect(name, 'khqr-MA-0001');
          saved = bytes;
          return true;
        },
      ),
      settle: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.ensureVisible(find.text('SAVE QR IMAGE'));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.text('SAVE QR IMAGE'));
      for (var i = 0; i < 50 && saved == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    await tester.pump();
    expect(saved!.sublist(1, 4), 'PNG'.codeUnits);
    expect(find.textContaining('QR image saved.'), findsOneWidget);
    // Stops the payment checks.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
