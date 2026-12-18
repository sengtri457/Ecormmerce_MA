import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/promotion_repository.dart';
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

Map<String, dynamic> _sampleCartPayload() => {
  'items': [
    {
      'id': 'ci-1',
      'variantId': 'var-1',
      'productId': 101,
      'title': 'Atelier Wool Coat',
      'brand': 'MA Atelier',
      'colorName': 'Black',
      'colorHex': '#000000',
      'size': 'M',
      'displayUnitPrice': 80.0,
      'originalPrice': 100.0,
      'lineTotal': 80.0,
      'quantity': 1,
      'availableStock': 5,
      'available': true,
      'selected': true,
    },
  ],
  'totalLineItems': 1,
  'totalQuantity': 1,
  'selectedQuantity': 1,
  'estimatedSubtotal': 80.0,
  'estimatedShippingFee': 2.5,
  'freeShippingThreshold': 100.0,
  'estimatedTotal': 82.5,
  'currency': 'USD',
  'pricingNote': 'Display prices only.',
};

void main() {
  group('RemoteCartRepository & RemotePromotionRepository', () {
    test('RemoteCartRepository calls all cart endpoints accurately', () async {
      final calls = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls.add('${options.method} ${options.path}');
        if (options.method == 'POST' && options.path == '/cart/items') {
          expect(options.data, {'variantId': 'var-1', 'quantity': 2});
        }
        if (options.method == 'PUT' && options.path == '/cart/items/ci-1') {
          expect(options.data, {'quantity': 3, 'selected': false});
        }
        if (options.method == 'PATCH' && options.path == '/cart/select-all') {
          expect(options.queryParameters['selected'], true);
        }
        if (options.method == 'DELETE' && options.path == '/cart') {
          return ResponseBody.fromString('', 204);
        }
        return _jsonBody({
          'statusCode': 200,
          'payload': _sampleCartPayload(),
        }, 200);
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
      );
      final repo = RemoteCartRepository(client);

      expect((await repo.getCurrentCart()).estimatedShippingFee, 2.5);
      await repo.addItem(variantId: 'var-1', quantity: 2);
      await repo.updateItem('ci-1', quantity: 3, selected: false);
      await repo.selectAll(true);
      await repo.moveItemToWishlist('ci-1');
      await repo.removeItem('ci-1');
      await repo.clearCart();

      expect(calls, [
        'GET /cart',
        'POST /cart/items',
        'PUT /cart/items/ci-1',
        'PATCH /cart/select-all',
        'POST /cart/items/ci-1/move-to-wishlist',
        'DELETE /cart/items/ci-1',
        'DELETE /cart',
      ]);
    });

    test('RemotePromotionRepository sends "subtotal" and NOT "orderSubtotal"', () async {
      Map<String, dynamic>? capturedBody;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        expect(options.method, 'POST');
        expect(options.path, '/promotions/validate');
        capturedBody = Map<String, dynamic>.from(options.data as Map);
        return _jsonBody({
          'statusCode': 200,
          'payload': {
            'promotionId': 'promo-1',
            'code': 'FIRST20',
            'valid': true,
            'discountType': 'FIXED_AMOUNT',
            'discountValue': 20.0,
            'evaluatedSubtotal': 120.0,
            'discountAmount': 20.0,
            'message': 'Welcome \$20 off applied',
          },
        }, 200);
      });

      final repo = RemotePromotionRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );
      final res = await repo.validatePromotion(
        code: ' first20 ',
        subtotal: 120.0,
      );

      expect(capturedBody, {'code': 'FIRST20', 'subtotal': 120.0});
      expect(capturedBody!.containsKey('orderSubtotal'), isFalse);
      expect(res.valid, isTrue);
      expect(res.discountAmount, 20.0);
    });
  });
}
