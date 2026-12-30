import 'package:ecormmerce_ma/controllers/order_controller.dart';
import 'package:ecormmerce_ma/controllers/refund_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/core/network/idempotency.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/repositories/order_repository.dart';
import 'package:ecormmerce_ma/repositories/refund_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _SequentialIdempotency extends IdempotencyKeyGenerator {
  int _counter = 0;

  @override
  String nextKey() => 'key-${++_counter}';
}

class _FakeOrderRepo implements OrderRepository {
  @override
  Future<CheckoutOrder> switchToCash(String orderId) =>
      throw UnimplementedError();

  final List<OrderStatus?> statusCalls = [];

  @override
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    statusCalls.add(status);
    if (page == 0) {
      return PaginationResponse<OrderSummary>(
        statusCode: 200,
        message: 'ok',
        page: 1,
        size: size,
        totalElements: 2,
        totalPages: 2,
        first: true,
        last: false,
        empty: false,
        hasNext: true,
        hasPrevious: false,
        payload: [
          OrderSummary(
            orderId: 'ord-1',
            orderNumber: 'MA-001',
            status: status ?? OrderStatus.paymentPending,
            itemCount: 1,
            totalAmount: 50,
            estimatedShipDate: '2026-12-23',
          ),
        ],
      );
    }
    return PaginationResponse<OrderSummary>(
      statusCode: 200,
      message: 'ok',
      page: 2,
      size: size,
      totalElements: 2,
      totalPages: 2,
      first: false,
      last: true,
      empty: false,
      hasNext: false,
      hasPrevious: true,
      payload: [
        // Include duplicate ord-1 to verify deduplication.
        const OrderSummary(
          orderId: 'ord-1',
          orderNumber: 'MA-001',
          status: OrderStatus.paymentPending,
          itemCount: 1,
          totalAmount: 50,
        ),
        const OrderSummary(
          orderId: 'ord-2',
          orderNumber: 'MA-002',
          status: OrderStatus.paid,
          itemCount: 2,
          totalAmount: 95,
          estimatedShipDate: '2026-12-24',
        ),
      ],
    );
  }

  @override
  Future<OrderDetail> getOrderDetail(String orderId) async {
    return OrderDetail(
      orderId: orderId,
      orderNumber: 'MA-001',
      status: OrderStatus.paymentPending,
      subtotal: 50,
      shippingFee: 0,
      discountAmount: 0,
      totalAmount: 50,
      estimatedShipDate: '2026-12-23',
    );
  }

  @override
  Future<OrderDetail> cancelOrder(String orderId, {String? note}) async {
    return OrderDetail(
      orderId: orderId,
      orderNumber: 'MA-001',
      status: OrderStatus.cancelled,
      subtotal: 50,
      shippingFee: 0,
      discountAmount: 0,
      totalAmount: 50,
      estimatedShipDate: null,
    );
  }
}

class _FakeRefundRepo implements RefundRepository {
  final List<String> receivedKeys = [];
  Object? nextSubmitError;
  RefundModel? existingRefund;

  @override
  Future<RefundModel> submitRefundRequest({
    required String orderId,
    required String reason,
    required String idempotencyKey,
    String? customerRefundAccount,
  }) async {
    receivedKeys.add(idempotencyKey);
    final err = nextSubmitError;
    if (err != null) {
      nextSubmitError = null;
      throw err;
    }
    return RefundModel(
      refundId: 'ref-1',
      orderId: orderId,
      orderNumber: 'MA-001',
      status: RefundStatus.requested,
      amount: 95,
      reason: reason,
      customerRefundAccount: customerRefundAccount,
    );
  }

  @override
  Future<RefundModel?> getOrderRefund(String orderId) async => existingRefund;

  @override
  Future<PaginationResponse<RefundModel>> getRefunds({
    RefundStatus? status,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    throw UnimplementedError();
  }
}

void main() {
  group('OrderController', () {
    test('paginates with deduplication, filters, and syncs cancel state', () async {
      final repo = _FakeOrderRepo();
      final controller = OrderController(orderRepository: repo);

      await controller.loadOrders();
      expect(controller.orders.length, 1);
      expect(controller.hasNext, isTrue);

      await controller.loadMore();
      expect(controller.orders.map((o) => o.orderId).toList(), [
        'ord-1',
        'ord-2',
      ]);
      expect(controller.hasNext, isFalse);

      final cancelled = await controller.cancelOrder('ord-1', note: 'Cancel');
      expect(cancelled?.status, OrderStatus.cancelled);
      expect(controller.orders.first.status, OrderStatus.cancelled);
      expect(controller.orders.first.hasVisibleEstimatedShipDate, isFalse);

      await controller.setFilter(OrderFilter.delivered);
      expect(repo.statusCalls.last, OrderStatus.delivered);
    });
  });

  group('RefundController', () {
    test('reuses Idempotency-Key on retry, regenerates on input change, resets on success', () async {
      final repo = _FakeRefundRepo();
      final controller = RefundController(
        refundRepository: repo,
        idempotency: _SequentialIdempotency(),
      );

      // Network/500 failure preserves key for identical retry.
      repo.nextSubmitError = const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Temporary error',
      );
      final first = await controller.submitRefundRequest(
        orderId: 'ord-1',
        reason: 'Defective seam',
        customerRefundAccount: 'bakong-1',
      );
      expect(first, isNull);
      expect(repo.receivedKeys, ['key-1']);

      // Retry with same inputs reuses key-1.
      final second = await controller.submitRefundRequest(
        orderId: 'ord-1',
        reason: 'Defective seam',
        customerRefundAccount: 'bakong-1',
      );
      expect(second?.status, RefundStatus.requested);
      expect(repo.receivedKeys, ['key-1', 'key-1']);
      expect(controller.currentIdempotencyKey, isNull);

      // Changed input generates a new key.
      repo.nextSubmitError = const ApiException(
        statusCode: 503,
        errorCode: 'Unavailable',
        message: 'Down',
      );
      await controller.submitRefundRequest(
        orderId: 'ord-1',
        reason: 'Reason A',
      );
      await controller.submitRefundRequest(
        orderId: 'ord-1',
        reason: 'Reason B',
      );
      expect(repo.receivedKeys, ['key-1', 'key-1', 'key-2', 'key-3']);
    });

    test('handles 409 Conflict by resetting key and fetching existing refund', () async {
      final repo = _FakeRefundRepo();
      repo.existingRefund = const RefundModel(
        refundId: 'ref-existing',
        orderId: 'ord-1',
        orderNumber: 'MA-001',
        status: RefundStatus.approved,
        amount: 95,
        reason: 'Existing request',
        reviewNote: 'In payout queue',
      );
      repo.nextSubmitError = const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'An active refund request already exists for this order.',
      );

      final controller = RefundController(
        refundRepository: repo,
        idempotency: _SequentialIdempotency(),
      );

      final result = await controller.submitRefundRequest(
        orderId: 'ord-1',
        reason: 'Duplicate try',
      );
      expect(result, isNull);
      expect(controller.isConflictError, isTrue);
      expect(controller.currentIdempotencyKey, isNull);
      expect(controller.currentRefund?.refundId, 'ref-existing');
      expect(controller.currentRefund?.reviewNote, 'In payout queue');
    });
  });
}
