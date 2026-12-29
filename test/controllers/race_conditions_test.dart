import 'dart:async';

import 'package:ecormmerce_ma/controllers/catalog_controller.dart';
import 'package:ecormmerce_ma/controllers/checkout_controller.dart';
import 'package:ecormmerce_ma/controllers/order_controller.dart';
import 'package:ecormmerce_ma/controllers/refund_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/repositories/checkout_repository.dart';
import 'package:ecormmerce_ma/repositories/order_repository.dart';
import 'package:ecormmerce_ma/repositories/refund_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

/// Regression tests for out-of-order network responses.
///
/// Real users type fast in search and tap filter tabs quickly; responses can
/// arrive in any order. The UI must always reflect the *latest* request.

PaginationResponse<T> _page<T>(List<T> items, {bool hasNext = false}) =>
    PaginationResponse<T>(
      statusCode: 200,
      message: 'OK',
      page: 1,
      size: 20,
      totalElements: items.length,
      totalPages: 1,
      first: true,
      last: !hasNext,
      empty: items.isEmpty,
      hasNext: hasNext,
      hasPrevious: false,
      payload: items,
    );

/// Catalog repo whose responses are completed manually by the test.
class _ControlledCatalogRepo implements CatalogRepository {
  @override
  Future<List<String>> getAvailableColors() async => const [];

  final List<(CatalogProductQuery, Completer<PaginationResponse<Product>>)>
  pending = [];

  @override
  Future<PaginationResponse<Product>> getProducts(CatalogProductQuery query) {
    final c = Completer<PaginationResponse<Product>>();
    pending.add((query, c));
    return c.future;
  }

  @override
  Future<List<String>> getAvailableSizes() async => const ['S', 'M'];

  @override
  Future<Product> getProductById(int id) => throw UnimplementedError();
}

class _ControlledOrderRepo implements OrderRepository {
  @override
  Future<CheckoutOrder> switchToCash(String orderId) =>
      throw UnimplementedError();

  final List<(OrderStatus?, int, Completer<PaginationResponse<OrderSummary>>)>
  listCalls = [];
  final Map<String, Completer<OrderDetail>> detailCalls = {};

  @override
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) {
    final c = Completer<PaginationResponse<OrderSummary>>();
    listCalls.add((status, page, c));
    return c.future;
  }

  @override
  Future<OrderDetail> getOrderDetail(String orderId) {
    final c = Completer<OrderDetail>();
    detailCalls[orderId] = c;
    return c.future;
  }

  @override
  Future<OrderDetail> cancelOrder(String orderId, {String? note}) =>
      throw UnimplementedError();
}

OrderSummary _summary(String id, OrderStatus status) => OrderSummary(
  orderId: id,
  orderNumber: 'MA-$id',
  status: status,
  itemCount: 1,
  totalAmount: 10,
);

OrderDetail _detail(String id) => OrderDetail(
  orderId: id,
  orderNumber: 'MA-$id',
  status: OrderStatus.paid,
  subtotal: 10,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 10,
);

void main() {
  group('CatalogController out-of-order responses', () {
    late List<Product> products;

    setUp(() => products = defaultFakeProducts());

    test('a slow response for an old search term never overwrites a newer one',
        () async {
      final repo = _ControlledCatalogRepo();
      final controller = CatalogController(repo, searchDebounce: Duration.zero);

      controller.onSearchChanged('bla'); // request #1 (slow)
      controller.onSearchChanged('blazer'); // request #2 (fast)
      expect(repo.pending, hasLength(2));
      expect(repo.pending[1].$1.searchTerm, 'blazer');

      // Newest request resolves first.
      repo.pending[1].$2.complete(_page([products.first]));
      await pumpEventQueue();
      expect(controller.products.map((p) => p.id), [products.first.id]);
      expect(controller.isLoading, isFalse);

      // Stale response arrives late with different data -> must be ignored.
      repo.pending[0].$2.complete(_page(products));
      await pumpEventQueue();
      expect(controller.products.map((p) => p.id), [products.first.id]);
      expect(controller.query.searchTerm, 'blazer');

      controller.dispose();
    });

    test('a stale error does not replace fresh results with an error banner',
        () async {
      final repo = _ControlledCatalogRepo();
      final controller = CatalogController(repo, searchDebounce: Duration.zero);

      controller.onSearchChanged('a');
      controller.onSearchChanged('ab');
      repo.pending[1].$2.complete(_page(products));
      await pumpEventQueue();

      repo.pending[0].$2.completeError(
        const ApiException(statusCode: 0, errorCode: 'NET', message: 'boom'),
      );
      await pumpEventQueue();

      expect(controller.errorMessage, isNull);
      expect(controller.products, hasLength(products.length));
      controller.dispose();
    });

    test('loadMore results from a previous filter are discarded', () async {
      final repo = _ControlledCatalogRepo();
      final controller = CatalogController(repo, searchDebounce: Duration.zero);

      final initial = controller.loadInitial();
      repo.pending[0].$2.complete(_page([products[0]], hasNext: true));
      await initial;

      unawaited(controller.loadMore()); // page 1 of old query, in flight
      expect(controller.isLoadingMore, isTrue);
      final applying = controller.applyFilters(sort: CatalogSortOption.topRated);

      // New filter result lands first.
      repo.pending[2].$2.complete(_page([products[1]]));
      await applying;
      // Old page-1 result lands afterwards: must NOT be appended.
      repo.pending[1].$2.complete(_page([products[0]]));
      await pumpEventQueue();

      expect(controller.products.map((p) => p.id), [products[1].id]);
      expect(controller.isLoadingMore, isFalse);
      controller.dispose();
    });

    test('responses arriving after dispose do not throw', () async {
      final repo = _ControlledCatalogRepo();
      final controller = CatalogController(repo, searchDebounce: Duration.zero);
      unawaited(controller.loadInitial());
      controller.dispose();

      repo.pending[0].$2.complete(_page(products));
      await pumpEventQueue();
      // Reaching here without "used after being disposed" is the assertion.
    });
  });

  group('OrderController out-of-order responses', () {
    test('rapid status-tab switches always show the latest tab', () async {
      final repo = _ControlledOrderRepo();
      final controller = OrderController(orderRepository: repo);

      unawaited(controller.setFilter(OrderFilter.pending));
      unawaited(controller.setFilter(OrderFilter.closed));
      expect(repo.listCalls, hasLength(2));

      repo.listCalls[1].$3.complete(
        _page([_summary('c1', OrderStatus.cancelled)]),
      );
      await pumpEventQueue();
      repo.listCalls[0].$3.complete(_page([_summary('p1', OrderStatus.paid)]));
      await pumpEventQueue();

      expect(controller.filter, OrderFilter.closed);
      expect(controller.orders.map((o) => o.orderId), ['c1']);
      expect(controller.isLoading, isFalse);
    });

    test('a slow detail for order A does not replace the opened order B',
        () async {
      final repo = _ControlledOrderRepo();
      final controller = OrderController(orderRepository: repo);

      final a = controller.loadOrderDetail('A');
      final b = controller.loadOrderDetail('B');

      repo.detailCalls['B']!.complete(_detail('B'));
      await b;
      repo.detailCalls['A']!.complete(_detail('A'));
      await a;

      expect(controller.selectedOrder?.orderId, 'B');
      expect(controller.isLoadingDetail, isFalse);
    });

    test('responses arriving after dispose do not throw', () async {
      final repo = _ControlledOrderRepo();
      final controller = OrderController(orderRepository: repo);

      unawaited(controller.loadOrders());
      unawaited(controller.loadOrderDetail('ord-1'));
      controller.dispose();

      repo.listCalls[0].$3.complete(_page([_summary('1', OrderStatus.paid)]));
      repo.detailCalls['ord-1']!.complete(_detail('ord-1'));
      await pumpEventQueue();
    });
  });

  group('CheckoutController & RefundController races and disposal', () {
    test('out-of-order loadPreview keeps the newest address preview', () async {
      final repo = _ControlledCheckoutRepo();
      final controller = CheckoutController(checkoutRepository: repo);

      final first = controller.loadPreview(shippingAddressId: 'addr-1');
      final second = controller.loadPreview(shippingAddressId: 'addr-2');

      repo.previewCalls['addr-2']!.complete(_previewFor('addr-2', 50));
      await second;
      expect(controller.preview?.shippingAddress?.shippingAddressId, 'addr-2');
      expect(controller.isLoadingPreview, isFalse);

      // Slow stale response for addr-1 lands afterwards -> ignored.
      repo.previewCalls['addr-1']!.complete(_previewFor('addr-1', 99));
      await first;

      expect(controller.preview?.shippingAddress?.shippingAddressId, 'addr-2');
      expect(controller.preview?.totalAmount, 50);
      expect(controller.isLoadingPreview, isFalse);
      controller.dispose();
    });

    test('CheckoutController loadPreview completing after dispose does not throw',
        () async {
      final repo = _ControlledCheckoutRepo();
      final controller = CheckoutController(checkoutRepository: repo);

      unawaited(controller.loadPreview(shippingAddressId: 'addr-1'));
      controller.dispose();

      repo.previewCalls['addr-1']!.complete(_previewFor('addr-1', 50));
      await pumpEventQueue();
    });

    test('RefundController loadOrderRefund completing after dispose does not throw',
        () async {
      final repo = _ControlledRefundRepo();
      final controller = RefundController(refundRepository: repo);

      unawaited(controller.loadOrderRefund('ord-1'));
      controller.dispose();

      repo.loadCalls['ord-1']!.complete(
        const RefundModel(
          refundId: 'ref-1',
          orderId: 'ord-1',
          orderNumber: 'MA-1',
          status: RefundStatus.requested,
          amount: 50,
          reason: 'Size issue',
        ),
      );
      await pumpEventQueue();
    });
  });
}

class _ControlledCheckoutRepo implements CheckoutRepository {
  final Map<String, Completer<CheckoutPreview>> previewCalls = {};

  @override
  Future<CheckoutPreview> previewCheckout({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  }) {
    final c = Completer<CheckoutPreview>();
    previewCalls[shippingAddressId] = c;
    return c.future;
  }

  @override
  Future<CheckoutOrder> placeOrder({
    required String shippingAddressId,
    required String idempotencyKey,
    String? promoCode,
    String? notes,
    String? paymentMethod,
  }) => throw UnimplementedError();
}

CheckoutPreview _previewFor(String addressId, double total) => CheckoutPreview(
  items: const [],
  shippingAddress: ShippingAddressSnapshot(
    shippingAddressId: addressId,
    recipientName: 'Test',
    recipientPhone: '+85512345678',
    street: 'Street $addressId',
    city: 'Phnom Penh',
    country: 'Cambodia',
  ),
  totalQuantity: 1,
  subtotal: total,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: total,
);

class _ControlledRefundRepo implements RefundRepository {
  final Map<String, Completer<RefundModel?>> loadCalls = {};

  @override
  Future<RefundModel?> getOrderRefund(String orderId) {
    final c = Completer<RefundModel?>();
    loadCalls[orderId] = c;
    return c.future;
  }

  @override
  Future<PaginationResponse<RefundModel>> getRefunds({
    RefundStatus? status,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) => throw UnimplementedError();

  @override
  Future<RefundModel> submitRefundRequest({
    required String orderId,
    required String reason,
    required String idempotencyKey,
    String? customerRefundAccount,
  }) => throw UnimplementedError();
}
