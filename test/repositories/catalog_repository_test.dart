import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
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
  group('RemoteCatalogRepository', () {
    test('getProducts serializes 0-based pagination, filters, sizes, and sort', () async {
      RequestOptions? captured;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        captured = options;
        return _jsonBody({
          'statusCode': 200,
          'message': 'Products retrieved successfully',
          'page': 1,
          'size': 20,
          'totalElements': 25,
          'totalPages': 2,
          'hasNext': true,
          'hasPrevious': false,
          'payload': [
            {
              'id': 101,
              'title': 'Atelier Cashmere Overcoat',
              'brand': 'MA Atelier',
              'basePrice': 296.0,
              'originalPrice': 370.0,
              'discountPercent': 20,
              'rating': 4.9,
              'reviewCount': 18,
              'isNew': true,
              'isFeatured': true,
              'images': [],
            },
          ],
        }, 200);
      });

      final repo = RemoteCatalogRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final result = await repo.getProducts(
        const CatalogProductQuery(
          searchTerm: 'cashmere',
          departmentId: 'dept-uuid-1',
          categoryId: 'cat-uuid-1',
          subcategoryId: 'sub-uuid-1',
          minPrice: 50,
          maxPrice: 400,
          sizes: ['S', 'M'],
          page: 0,
          size: 20,
          sort: 'basePrice,asc',
        ),
      );

      expect(captured?.path, '/catalog/products');
      expect(captured?.queryParameters['searchTerm'], 'cashmere');
      expect(captured?.queryParameters['departmentId'], 'dept-uuid-1');
      expect(captured?.queryParameters['categoryId'], 'cat-uuid-1');
      expect(captured?.queryParameters['subcategoryId'], 'sub-uuid-1');
      expect(captured?.queryParameters['minPrice'], 50);
      expect(captured?.queryParameters['maxPrice'], 400);
      expect(captured?.queryParameters['sizes'], ['S', 'M']);
      expect(captured?.queryParameters['page'], 0);
      expect(captured?.queryParameters['size'], 20);
      expect(captured?.queryParameters['sort'], 'basePrice,asc');

      expect(result.page, 1);
      expect(result.hasNext, isTrue);
      expect(result.totalElements, 25);
      expect(result.payload.single.title, 'Atelier Cashmere Overcoat');
    });

    test('getAvailableSizes and getProductById parse SuccessResponse', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.path == '/catalog/sizes') {
          return _jsonBody({
            'statusCode': 200,
            'payload': ['XS', 'S', 'M', 'L'],
          }, 200);
        }
        return _jsonBody({
          'statusCode': 200,
          'payload': {
            'id': 101,
            'title': 'Silk Dress',
            'brand': 'MA Atelier',
            'basePrice': 180.0,
          },
        }, 200);
      });

      final repo = RemoteCatalogRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final sizes = await repo.getAvailableSizes();
      final product = await repo.getProductById(101);

      expect(sizes, ['XS', 'S', 'M', 'L']);
      expect(product.id, 101);
      expect(product.price, 180.0);
    });
  });
}
