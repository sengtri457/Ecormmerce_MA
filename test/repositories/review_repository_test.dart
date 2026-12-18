import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/repositories/review_repository.dart';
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
  group('RemoteReviewRepository', () {
    test('fetches reviews, summary, and /reviews/me', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.path == '/catalog/products/101/reviews') {
          expect(options.queryParameters['page'], 0);
          return _jsonBody({
            'statusCode': 200,
            'page': 1,
            'size': 10,
            'totalElements': 1,
            'totalPages': 1,
            'hasNext': false,
            'payload': [
              {
                'id': 'rev-1',
                'productId': 101,
                'reviewerName': 'Dara',
                'rating': 5.0,
                'verifiedPurchase': true,
              },
            ],
          }, 200);
        }
        if (options.path == '/catalog/products/101/reviews/summary') {
          return _jsonBody({
            'statusCode': 200,
            'payload': {
              'productId': 101,
              'averageRating': 5.0,
              'reviewCount': 1,
              'ratingDistribution': {'5': 1},
            },
          }, 200);
        }
        return _jsonBody({
          'statusCode': 200,
          'payload': {
            'productId': 101,
            'eligibleToReview': true,
            'hasReviewed': false,
            'review': null,
          },
        }, 200);
      });

      final repo = RemoteReviewRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final page = await repo.getProductReviews(101);
      final summary = await repo.getRatingSummary(101);
      final status = await repo.getMyReviewStatus(101);

      expect(page.payload.single.id, 'rev-1');
      expect(summary.averageRating, 5.0);
      expect(status.eligibleToReview, isTrue);
    });

    test('createReview surfaces 403 FORBIDDEN for non-verified buyer', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonBody({
          'statusCode': 403,
          'error': 'FORBIDDEN',
          'message': 'Purchase required before reviewing.',
        }, 403);
      });

      final repo = RemoteReviewRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      await expectLater(
        () => repo.createReview(101, rating: 5.0, title: 'Nice', comment: 'Good'),
        throwsA(isA<ApiException>().having((e) => e.isForbidden, 'isForbidden', isTrue)),
      );
    });

    test('updateReview and deleteReview call expected endpoints', () async {
      final calls = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls.add('${options.method} ${options.path}');
        if (options.method == 'PUT') {
          return _jsonBody({
            'statusCode': 200,
            'payload': {
              'id': 'rev-1',
              'productId': 101,
              'reviewerName': 'Dara',
              'rating': 4.0,
              'title': 'Updated',
              'verifiedPurchase': true,
            },
          }, 200);
        }
        return ResponseBody.fromString('', 204);
      });

      final repo = RemoteReviewRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      final updated = await repo.updateReview(
        101,
        'rev-1',
        rating: 4.0,
        title: 'Updated',
      );
      await repo.deleteReview(101, 'rev-1');

      expect(updated.rating, 4.0);
      expect(calls, [
        'PUT /products/101/reviews/rev-1',
        'DELETE /products/101/reviews/rev-1',
      ]);
    });
  });
}
