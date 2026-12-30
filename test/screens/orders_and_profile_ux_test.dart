import 'dart:math';

import 'package:ecormmerce_ma/controllers/order_controller.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/product/widgets/rate_product_bottom_sheet.dart';
import 'package:ecormmerce_ma/screens/profile/edit_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

OrderDetail _order(
  OrderStatus status, {
  List<OrderStatusHistoryEntry> history = const [],
}) => OrderDetail(
  orderId: status.apiValue,
  orderNumber: 'MA-${status.apiValue}',
  status: status,
  subtotal: 120,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 120,
  items: const [
    CheckoutItemSnapshot(
      variantId: 'v1',
      productId: 101,
      sku: 'SKU-1',
      title: 'Ordered Blazer',
      brand: 'MA ATELIER',
      colorName: 'Black',
      size: 'M',
      unitPrice: 120,
      quantity: 1,
      lineTotal: 120,
    ),
  ],
  statusHistory: history,
);

/// Serves [statuses] in order, a few per page.
class _PagedOrderRepo extends FakeOrderRepository {
  final List<OrderStatus> statuses;

  _PagedOrderRepo(this.statuses);

  @override
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    final start = page * size;
    final end = min(start + size, statuses.length);
    final hasNext = end < statuses.length;
    return PaginationResponse<OrderSummary>(
      statusCode: 200,
      message: 'OK',
      page: page + 1,
      size: size,
      totalElements: statuses.length,
      totalPages: (statuses.length / size).ceil(),
      first: page == 0,
      last: !hasNext,
      empty: false,
      hasNext: hasNext,
      hasPrevious: page > 0,
      payload: [
        for (var i = start; i < end; i++)
          OrderSummary(
            orderId: '$i',
            orderNumber: 'MA-$i',
            status: statuses[i],
            itemCount: 1,
            totalAmount: 10,
          ),
      ],
    );
  }
}

void main() {
  FakeAppHarness harnessWith(Iterable<OrderDetail> orders) =>
      buildFakeAppHarness(signedIn: true, initialOrders: orders.toList());

  Future<void> pump(
    WidgetTester tester,
    FakeAppHarness harness,
    Widget screen,
  ) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  Set<OrderStatus> shownStatuses() => {
    for (final status in OrderStatus.values)
      if (find.text('MA-${status.apiValue}').evaluate().isNotEmpty) status,
  };

  testWidgets('order history has five filters that cover every status', (
    tester,
  ) async {
    await pump(
      tester,
      harnessWith(OrderStatus.values.map(_order)),
      const OrderHistoryScreen(),
    );

    expect(
      tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .map((chip) => (chip.label as Text).data),
      ['All', 'Pending', 'Active', 'Delivered', 'Closed'],
    );
    expect(shownStatuses(), OrderStatus.values.toSet());

    final seen = <OrderStatus>[];
    for (final label in ['Pending', 'Active', 'Delivered', 'Closed']) {
      await tester.tap(find.widgetWithText(ChoiceChip, label));
      await tester.pumpAndSettle();
      seen.addAll(shownStatuses());
    }
    expect(seen, unorderedEquals(OrderStatus.values));
  });

  test('a grouped filter skips pages that have no match', () async {
    const cancelled = OrderStatus.cancelled;
    final controller = OrderController(
      orderRepository: _PagedOrderRepo([
        cancelled, cancelled, //
        cancelled, OrderStatus.paid,
        cancelled, cancelled,
        OrderStatus.processing,
      ]),
      initialFilter: OrderFilter.active,
      pageSize: 2,
    );
    addTearDown(controller.dispose);

    await controller.loadOrders();
    expect(controller.orders.map((o) => o.orderId), ['3']);
    expect(controller.hasNext, isTrue);

    await controller.loadMore();
    expect(controller.orders.map((o) => o.orderId), ['3', '6']);
    expect(controller.hasNext, isFalse);
  });

  testWidgets('receipts list every order that was paid for', (tester) async {
    await pump(
      tester,
      harnessWith([
        ...OrderStatus.values.map(_order),
        const OrderDetail(
          orderId: 'cash-1',
          orderNumber: 'MA-CASH-DUE',
          status: OrderStatus.outForDelivery,
          paymentMethod: 'CASH_ON_DELIVERY',
          subtotal: 50,
          shippingFee: 0,
          discountAmount: 0,
          totalAmount: 50,
        ),
      ]),
      const UserProfileScreen(),
    );
    await tester.tap(find.text('Invoices & Receipts'));
    await tester.pumpAndSettle();

    // Nothing has been paid for it yet.
    expect(find.text('MA-CASH-DUE'), findsNothing);

    expect(
      shownStatuses(),
      OrderStatus.values.toSet()
        ..removeAll([OrderStatus.paymentPending, OrderStatus.cancelled]),
    );
    expect(find.byType(ChoiceChip), findsNothing);
  });

  testWidgets('the timeline line reaches past a long note', (tester) async {
    final note = 'Held at the warehouse for inspection. ' * 12;
    await pump(
      tester,
      harnessWith([
        _order(
          OrderStatus.processing,
          history: [
            OrderStatusHistoryEntry(
              id: '2',
              toStatus: 'PROCESSING',
              note: note,
            ),
            const OrderStatusHistoryEntry(id: '1', toStatus: 'PAID'),
          ],
        ),
      ]),
      const OrderDetailScreen(orderId: 'PROCESSING'),
    );
    // Closed at first: the progress line already says where the order is.
    expect(find.text(note), findsNothing);
    await tester.tap(find.text('Order updates'));
    await tester.pumpAndSettle();

    final line = find.byWidgetPredicate(
      (w) => w is Container && w.constraints?.maxWidth == 1,
    );
    expect(line, findsOneWidget);
    expect(
      tester.getRect(line).bottom,
      greaterThanOrEqualTo(tester.getRect(find.text(note)).bottom),
    );
  });

  testWidgets('an ordered item opens its product page', (tester) async {
    await pump(
      tester,
      harnessWith([_order(OrderStatus.paid)]),
      const OrderDetailScreen(orderId: 'PAID'),
    );
    expect(find.text('Write a review'), findsNothing);

    await tester.tap(find.text('Ordered Blazer'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
    expect(find.byType(RateProductBottomSheet), findsNothing);
  });

  testWidgets('a delivered item goes straight to the review form', (
    tester,
  ) async {
    await pump(
      tester,
      harnessWith([_order(OrderStatus.delivered)]),
      const OrderDetailScreen(orderId: 'DELIVERED'),
    );
    await tester.tap(find.text('Write a review'));
    await tester.pumpAndSettle();

    expect(find.byType(RateProductBottomSheet), findsOneWidget);
  });

  testWidgets('an ordered item that cannot load is not offered for sale', (
    tester,
  ) async {
    final harness = harnessWith([_order(OrderStatus.delivered)]);
    harness.catalogRepo.failDetail = true;
    await pump(tester, harness, const OrderDetailScreen(orderId: 'DELIVERED'));
    await tester.tap(find.text('Ordered Blazer'));
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.textContaining('Add to bag'), findsNothing);

    harness.catalogRepo.failDetail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add to bag'), findsOneWidget);
  });

  testWidgets('saving never clears a phone number that failed to load', (
    tester,
  ) async {
    final harness = harnessWith(const []);
    final users = harness.userRepo..failProfile = true;
    // Leaves the stand-in profile, which has no phone number.
    await harness.dependencies.authController.restoreSession();
    await pump(tester, harness, const EditProfileScreen());
    expect(find.text('Save changes'), findsNothing);

    users.failProfile = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Chan Dara');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(users.lastUpdate?['fullName'], 'Chan Dara');
    expect(users.lastUpdate?['phoneNumber'], '+85512345678');
  });

  testWidgets('the avatar only loads after PREVIEW', (tester) async {
    await pump(tester, harnessWith(const []), const EditProfileScreen());
    ImageProvider? avatar() =>
        tester.widget<CircleAvatar>(find.byType(CircleAvatar)).backgroundImage;
    Future<void> tapText(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    expect(find.text('Preview'), findsNothing);
    await tapText('Use custom avatar URL');
    final field = find.byType(TextFormField).last;

    await tester.enterText(field, 'not a url');
    await tapText('Preview');
    expect(find.text('Enter a valid http or https URL.'), findsOneWidget);
    expect(avatar(), isNull);

    const url = 'https://example.com/me.jpg';
    await tester.enterText(field, url);
    await tester.pumpAndSettle();
    expect(avatar(), isNull);
    await tapText('Preview');
    expect(avatar(), const NetworkImage(url));
  });
}
