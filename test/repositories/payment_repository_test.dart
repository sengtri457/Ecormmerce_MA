import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/repositories/payment_repository.dart';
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

Map<String, dynamic> _samplePaymentJson({String status = 'PENDING'}) => {
  'paymentId': 'pay-1',
  'orderId': 'ord-1',
  'orderNumber': 'MA-20261221-001',
  'orderStatus': status == 'PAID' ? 'PAID' : 'PENDING_PAYMENT',
  'paymentStatus': status,
  'amount': 108.0,
  'currency': 'USD',
  'qrPayload': '000201010212',
};

void main() {
  group('RemotePaymentRepository', () {
    test('omits currency when null, and calls initiate/status/verify endpoints', () async {
      final calls = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls.add('${options.method} ${options.path}');
        if (options.path == '/payments/khqr/initiate') {
          final body = Map<String, dynamic>.from(options.data as Map);
          if (calls.length == 1) {
            expect(body, {'orderId': 'ord-1'});
            expect(body.containsKey('currency'), isFalse);
          } else {
            expect(body, {'orderId': 'ord-1', 'currency': 'USD'});
          }
          return _jsonBody({
            'statusCode': 201,
            'payload': _samplePaymentJson(),
          }, 201);
        }
        return _jsonBody({
          'statusCode': 200,
          'payload': _samplePaymentJson(
            status: options.method == 'POST' ? 'PAID' : 'PENDING',
          ),
        }, 200);
      });

      final repo = RemotePaymentRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      await repo.initiateKhqr(orderId: 'ord-1');
      await repo.initiateKhqr(orderId: 'ord-1', currency: 'usd');
      await repo.getPaymentStatus('ord-1');
      final verified = await repo.verifyPayment('ord-1');

      expect(verified.isPaid, isTrue);
      expect(calls, [
        'POST /payments/khqr/initiate',
        'POST /payments/khqr/initiate',
        'GET /payments/khqr/status/ord-1',
        'POST /payments/khqr/verify/ord-1',
      ]);
    });

    test('maps 429 RATE_LIMIT_EXCEEDED to ApiException.isRateLimited', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonBody({
          'statusCode': 429,
          'error': 'RATE_LIMIT_EXCEEDED',
          'message': 'Please wait before verifying again.',
        }, 429);
      });

      final repo = RemotePaymentRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      expect(
        () => repo.verifyPayment('ord-1'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.isRateLimited,
            'isRateLimited',
            isTrue,
          ),
        ),
      );
    });
  });
}
