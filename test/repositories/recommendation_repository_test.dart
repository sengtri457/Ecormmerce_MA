import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/repositories/recommendation_repository.dart';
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

Map<String, dynamic> _feedEnvelope(String surface, String strategy) => {
  'statusCode': 200,
  'message': 'Recommendations retrieved successfully',
  'payload': {
    'surface': surface,
    'strategy': strategy,
    'items': [
      {
        'product': {
          'id': 104,
          'uuidId': 'prod-uuid-104',
          'title': 'Merino Turtleneck',
          'brand': 'MA ATELIER',
          'basePrice': 85.0,
          'originalPrice': 110.0,
          'discountPercent': 23,
          'rating': 4.8,
          'reviewCount': 14,
          'isNew': true,
          'isFeatured': false,
          'images': [],
          'variants': [],
        },
        'reason': 'Trending now',
        'score': 42.0,
        'strategy': strategy,
      },
    ],
  },
};

void main() {
  test('getForYou clamps limit, deduplicates/caps CSV IDs, and omits empty params', () async {
    RequestOptions? captured;
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.httpClientAdapter = _FakeHttpAdapter((options) async {
      captured = options;
      return _jsonBody(_feedEnvelope('HOME_FOR_YOU', 'HYBRID'), 200);
    });

    final repo = RemoteRecommendationRepository(
      ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
    );

    final feed = await repo.getForYou(
      limit: 99,
      departmentId: '   ',
      recentProductIds: [-1, 0, 1, 2, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
      excludeProductIds: const [],
    );

    expect(captured?.path, '/recommendations/for-you');
    expect(captured?.queryParameters['limit'], 20);
    expect(captured?.queryParameters.containsKey('departmentId'), isFalse);
    expect(
      captured?.queryParameters['recentProductIds'],
      '1,2,3,4,5,6,7,8,9,10',
    );
    expect(captured?.queryParameters.containsKey('excludeProductIds'), isFalse);
    expect(feed.surface, RecommendationSurface.homeForYou);
    expect(feed.items.single.product.id, 104);
  });

  test('getSimilarProducts and getCartCrossSell hit exact endpoints and parse feeds', () async {
    final paths = <String>[];
    final queries = <Map<String, dynamic>>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.httpClientAdapter = _FakeHttpAdapter((options) async {
      paths.add(options.path);
      queries.add(Map<String, dynamic>.from(options.queryParameters));
      if (options.path.contains('/similar')) {
        return _jsonBody(_feedEnvelope('PRODUCT_SIMILAR', 'SIMILAR'), 200);
      }
      return _jsonBody(_feedEnvelope('BAG_CROSS_SELL', 'COMPLEMENTARY'), 200);
    });

    final repo = RemoteRecommendationRepository(
      ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
    );

    final similar = await repo.getSimilarProducts(101, limit: 6);
    final crossSell = await repo.getCartCrossSell(
      limit: 4,
      seedProductIds: [101, 102, 101],
    );

    expect(paths, [
      '/recommendations/products/101/similar',
      '/recommendations/cart-cross-sell',
    ]);
    expect(queries[0]['limit'], 6);
    expect(queries[1]['limit'], 4);
    expect(queries[1]['seedProductIds'], '101,102');
    expect(similar.strategy, RecommendationStrategy.similar);
    expect(crossSell.strategy, RecommendationStrategy.complementary);
  });

  test('recordProductView handles 204 and recordEvent handles 202 and maps 429', () async {
    final calls = <(String, Object?)>[];
    var return429 = false;
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.httpClientAdapter = _FakeHttpAdapter((options) async {
      calls.add((options.path, options.data));
      if (return429) {
        return _jsonBody(
          {
            'statusCode': 429,
            'error': 'RATE_LIMIT_EXCEEDED',
            'message': 'Too many events',
          },
          429,
        );
      }
      return ResponseBody.fromString(
        '',
        options.path.endsWith('/views') ? 204 : 202,
      );
    });

    final repo = RemoteRecommendationRepository(
      ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
    );

    await repo.recordProductView(101);
    await repo.recordEvent(
      const RecommendationEventPayload(
        surface: RecommendationSurface.homeForYou,
        eventType: RecommendationEventType.click,
        productId: 104,
        strategy: RecommendationStrategy.hybrid,
        position: 0,
        sessionKey: 'guest-uuid',
      ),
    );

    expect(calls[0].$1, '/recommendations/views');
    expect(calls[0].$2, {'productId': 101});
    expect(calls[1].$1, '/recommendations/events');
    expect((calls[1].$2 as Map)['eventType'], 'CLICK');

    return429 = true;
    await expectLater(
      () => repo.recordEvent(
        const RecommendationEventPayload(
          surface: RecommendationSurface.homeForYou,
          eventType: RecommendationEventType.impression,
          productId: 104,
          strategy: RecommendationStrategy.hybrid,
        ),
      ),
      throwsA(isA<ApiException>().having((e) => e.isRateLimited, '429', isTrue)),
    );
  });
}
