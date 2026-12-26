import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/repositories/checkout_repository.dart';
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
  group('RemoteCheckoutRepository', () {
    test(
      'previewCheckout and placeOrder send expected payloads and Idempotency-Key header',
      () async {
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
        dio.httpClientAdapter = _FakeHttpAdapter((options) async {
          if (options.path == '/checkout/preview') {
            expect(options.method, 'POST');
            expect(options.data, {
              'shippingAddressId': 'addr-1',
              'promoCode': 'FIRST20',
            });
            return _jsonBody({
              'statusCode': 200,
              'payload': {
                'items': [],
                'totalQuantity': 1,
                'subtotal': 120.0,
                'shippingFee': 0.0,
                'discountAmount': 20.0,
                'totalAmount': 100.0,
                'appliedPromoCode': 'FIRST20',
                'estimatedShipDate': '2026-12-22',
                'refundWindowDays': 7,
              },
            }, 200);
          }

          expect(options.method, 'POST');
          expect(options.path, '/checkout/place-order');
          expect(options.headers['Idempotency-Key'], 'idem-uuid-123');
          expect(options.data, {
            'shippingAddressId': 'addr-1',
            'idempotencyKey': 'idem-uuid-123',
            'promoCode': 'FIRST20',
            'notes': 'Ring bell',
          });
          return _jsonBody({
            'statusCode': 201,
            'payload': {
              'orderId': 'ord-1',
              'orderNumber': 'MA-20261219-001',
              'status': 'PENDING_PAYMENT',
              'subtotal': 120.0,
              'shippingFee': 0.0,
              'discountAmount': 20.0,
              'totalAmount': 100.0,
              'estimatedShipDate': '2026-12-22',
              'refundWindowDays': 7,
            },
          }, 201);
        });

        final repo = RemoteCheckoutRepository(
          ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
        );

        final preview = await repo.previewCheckout(
          shippingAddressId: 'addr-1',
          promoCode: ' first20 ',
          notes: '   ',
        );
        expect(preview.estimatedShipDate, '2026-12-22');

        final order = await repo.placeOrder(
          shippingAddressId: 'addr-1',
          idempotencyKey: 'idem-uuid-123',
          promoCode: 'first20',
          notes: 'Ring bell',
        );
        expect(order.orderNumber, 'MA-20261219-001');
      },
    );

    test(
      'placeOrder sends the payment method only when there is one',
      () async {
        final bodies = <Map>[];
        final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
        dio.httpClientAdapter = _FakeHttpAdapter((options) async {
          bodies.add(options.data as Map);
          return _jsonBody({
            'statusCode': 201,
            'payload': {'orderId': 'ord-1', 'status': 'PROCESSING'},
          }, 201);
        });
        final repo = RemoteCheckoutRepository(
          ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
        );

        await repo.placeOrder(
          shippingAddressId: 'addr-1',
          idempotencyKey: 'k',
          paymentMethod: 'CASH_ON_DELIVERY',
        );
        await repo.placeOrder(shippingAddressId: 'addr-1', idempotencyKey: 'k');

        expect(bodies.first['paymentMethod'], 'CASH_ON_DELIVERY');
        expect(bodies.last.containsKey('paymentMethod'), isFalse);
      },
    );

    test('placeOrder surfaces 409 Conflict as ApiException', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonBody({
          'statusCode': 409,
          'error': 'CONFLICT',
          'message': 'Insufficient stock for Atelier Wool Coat (M).',
        }, 409);
      });

      final repo = RemoteCheckoutRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      expect(
        () => repo.placeOrder(
          shippingAddressId: 'addr-1',
          idempotencyKey: 'idem-uuid-123',
        ),
        throwsA(
          isA<ApiException>().having((e) => e.isConflict, 'isConflict', isTrue),
        ),
      );
    });
  });
}
