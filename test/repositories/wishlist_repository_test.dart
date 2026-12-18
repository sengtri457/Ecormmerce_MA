import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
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
  group('RemoteWishlistRepository', () {
    test('calls GET, POST, DELETE 204, and CHECK wishlist endpoints', () async {
      final recordedRequests = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        recordedRequests.add('${options.method} ${options.path}');
        if (options.method == 'GET' && options.path == '/wishlist') {
          expect(options.queryParameters['page'], 0);
          expect(options.queryParameters['size'], 20);
          return _jsonBody({
            'statusCode': 200,
            'page': 1,
            'size': 20,
            'totalElements': 1,
            'totalPages': 1,
            'hasNext': false,
            'payload': [
              {
                'productId': 101,
                'productUuid': 'uuid-101',
                'title': 'Atelier Overcoat',
                'brand': 'MA Atelier',
                'basePrice': 296.0,
                'originalPrice': 370.0,
                'discountPercent': 20,
                'rating': 5.0,
                'reviewCount': 4,
                'inStock': true,
                'variants': [
                  {
                    'id': 'var-m',
                    'sku': 'COAT-M',
                    'colorName': 'Black',
                    'colorHex': '#000000',
                    'size': 'M',
                    'stockQuantity': 3,
                  },
                ],
              },
            ],
          }, 200);
        }
        if (options.method == 'POST' && options.path == '/wishlist/101') {
          return _jsonBody({
            'statusCode': 201,
            'payload': {
              'productId': 101,
              'productUuid': 'uuid-101',
              'title': 'Atelier Overcoat',
              'brand': 'MA Atelier',
              'basePrice': 296.0,
              'originalPrice': 370.0,
              'inStock': true,
              'variants': [],
            },
          }, 201);
        }
        if (options.method == 'DELETE' && options.path == '/wishlist/101') {
          return ResponseBody.fromString('', 204);
        }
        if (options.method == 'GET' && options.path == '/wishlist/check/101') {
          return _jsonBody({
            'statusCode': 200,
            'payload': {'productId': 101, 'inWishlist': true},
          }, 200);
        }
        return _jsonBody({'statusCode': 404, 'message': 'Not found'}, 404);
      });

      final repo = RemoteWishlistRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final page = await repo.getWishlist(page: 0, size: 20);
      expect(page.payload, hasLength(1));
      expect(page.payload.single.variants.single.id, 'var-m');

      final added = await repo.addToWishlist(101);
      expect(added.productId, 101);

      await repo.removeFromWishlist(101);

      final check = await repo.checkWishlist(101);
      expect(check.inWishlist, isTrue);

      expect(recordedRequests, [
        'GET /wishlist',
        'POST /wishlist/101',
        'DELETE /wishlist/101',
        'GET /wishlist/check/101',
      ]);
    });
  });
}
