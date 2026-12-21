import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/repositories/order_repository.dart';
import 'package:ecormmerce_ma/repositories/refund_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;

  _FakeHttpAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('RemoteOrderRepository', () {
    test('lists orders with filters, loads detail, and cancels order', () async {
      final calls = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls.add('${options.method} ${options.path}');
        if (options.path == '/orders') {
          expect(options.queryParameters['status'], 'PAID');
          expect(options.queryParameters['page'], 1);
          expect(options.queryParameters['size'], 10);
          return _jsonBody({
            'statusCode': 200,
            'page': 2,
            'size': 10,
            'totalElements': 11,
            'totalPages': 2,
            'hasNext': false,
            'payload': [
              {
                'orderId': 'ord-1',
                'orderNumber': 'MA-001',
                'status': 'PAID',
                'itemCount': 1,
                'totalAmount': 80.0,
                'currency': 'USD',
              },
            ],
          }, 200);
        }
        if (options.path == '/orders/ord-1' && options.method == 'GET') {
          return _jsonBody({
            'statusCode': 200,
            'payload': {
              'orderId': 'ord-1',
              'orderNumber': 'MA-001',
              'status': 'PAYMENT_PENDING',
              'subtotal': 80.0,
              'shippingFee': 0.0,
              'discountAmount': 0.0,
              'totalAmount': 80.0,
            },
          }, 200);
        }
        if (options.path == '/orders/ord-1/cancel') {
          final body = Map<String, dynamic>.from(options.data as Map);
          expect(body, {'note': 'Changed mind'});
          return _jsonBody({
            'statusCode': 200,
            'payload': {
              'orderId': 'ord-1',
              'orderNumber': 'MA-001',
              'status': 'CANCELLED',
              'subtotal': 80.0,
              'shippingFee': 0.0,
              'discountAmount': 0.0,
              'totalAmount': 80.0,
            },
          }, 200);
        }
        return _jsonBody({'statusCode': 404, 'message': 'Not found'}, 404);
      });

      final repo = RemoteOrderRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final page = await repo.getOrders(
        status: OrderStatus.paid,
        page: 1,
        size: 10,
      );
      expect(page.payload.single.orderNumber, 'MA-001');

      final detail = await repo.getOrderDetail('ord-1');
      expect(detail.status, OrderStatus.paymentPending);

      final cancelled = await repo.cancelOrder('ord-1', note: 'Changed mind');
      expect(cancelled.status, OrderStatus.cancelled);

      expect(calls, [
        'GET /orders',
        'GET /orders/ord-1',
        'POST /orders/ord-1/cancel',
      ]);
    });
  });

  group('RemoteRefundRepository', () {
    test('sends idempotency header and body, returns null on 404, lists refunds', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.path == '/orders/ord-1/refund-request' &&
            options.method == 'POST') {
          expect(options.headers['Idempotency-Key'], 'idem-uuid-1');
          final body = Map<String, dynamic>.from(options.data as Map);
          expect(body, {
            'reason': 'Item damaged',
            'customerRefundAccount': '012345678',
            'idempotencyKey': 'idem-uuid-1',
          });
          return _jsonBody({
            'statusCode': 201,
            'payload': {
              'refundId': 'ref-1',
              'orderId': 'ord-1',
              'orderNumber': 'MA-001',
              'status': 'REQUESTED',
              'amount': 80.0,
              'currency': 'USD',
              'reason': 'Item damaged',
            },
          }, 201);
        }
        if (options.path == '/orders/ord-missing/refund-request' &&
            options.method == 'GET') {
          return _jsonBody({
            'statusCode': 404,
            'error': 'RESOURCE_NOT_FOUND',
            'message': 'Refund request not found for order.',
          }, 404);
        }
        if (options.path == '/refunds' && options.method == 'GET') {
          expect(options.queryParameters['status'], 'APPROVED');
          return _jsonBody({
            'statusCode': 200,
            'page': 1,
            'size': 20,
            'totalElements': 1,
            'totalPages': 1,
            'hasNext': false,
            'payload': [
              {
                'refundId': 'ref-2',
                'orderId': 'ord-2',
                'orderNumber': 'MA-002',
                'status': 'APPROVED',
                'amount': 45.0,
                'currency': 'USD',
                'reason': 'Size issue',
              },
            ],
          }, 200);
        }
        return _jsonBody({'statusCode': 404, 'message': 'Not found'}, 404);
      });

      final repo = RemoteRefundRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final created = await repo.submitRefundRequest(
        orderId: 'ord-1',
        reason: 'Item damaged',
        idempotencyKey: 'idem-uuid-1',
        customerRefundAccount: '012345678',
      );
      expect(created.status, RefundStatus.requested);

      final missing = await repo.getOrderRefund('ord-missing');
      expect(missing, isNull);

      final list = await repo.getRefunds(status: RefundStatus.approved);
      expect(list.payload.single.refundId, 'ref-2');
    });
  });
}
