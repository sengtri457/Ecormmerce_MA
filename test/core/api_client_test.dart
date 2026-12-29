import 'dart:convert';
import 'dart:io' show HttpDate;
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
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
  group('ApiClient', () {
    test('injects Authorization Bearer and X-Request-ID headers', () async {
      RequestOptions? captured;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        captured = options;
        return _jsonBody({'statusCode': 200, 'payload': {'ok': true}}, 200);
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
        accessTokenProvider: () => 'jwt-token-123',
      );

      final result = await client.get('/users/me');
      expect(result['payload'], {'ok': true});
      expect(captured?.headers['Authorization'], 'Bearer jwt-token-123');
      expect(captured?.headers['X-Request-ID'], isNotEmpty);
    });

    test('a lost connection is explained in plain words', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter(
        (options) => throw DioException.connectionError(
          requestOptions: options,
          reason: 'XMLHttpRequest onError',
        ),
      );
      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
        accessTokenProvider: () => null,
      );

      await expectLater(
        client.get('/products'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 0)
              .having(
                (e) => e.message,
                'message',
                ApiException.connectionMessage,
              ),
        ),
      );
    });

    test('serverNow follows the Date header when the clock is off', () async {
      String? date;
      var status = 200;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter(
        (options) async => _jsonBody({}, status)
          ..headers.addAll({
            if (date case final value?) 'date': [value],
          }),
      );
      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
      );
      Future<int> secondsBehind(String? header) async {
        date = header;
        try {
          await client.get('/store/settings');
        } on ApiException catch (_) {}
        return DateTime.now().difference(client.serverNow()).inSeconds;
      }

      String minutesAgo(int minutes) =>
          HttpDate.format(DateTime.now().subtract(Duration(minutes: minutes)));

      expect(await secondsBehind(null), 0);
      expect(await secondsBehind(HttpDate.format(DateTime.now())), 0);
      expect(await secondsBehind(minutesAgo(10)), closeTo(600, 2));
      expect(await secondsBehind('not a date'), closeTo(600, 2));
      status = 500;
      expect(await secondsBehind(minutesAgo(20)), closeTo(1200, 2));
      expect(await secondsBehind(HttpDate.format(DateTime.now())), closeTo(0, 2));
    });

    test('a fast phone clock does not expire a new payment', () async {
      final deps = AppDependencies.createDefault(
        config: AppConfig.resolve(isAndroid: false),
      );
      addTearDown(deps.authController.dispose);
      // The phone is 10 minutes ahead, and the order is held for 5.
      final serverNow = DateTime.now().toUtc().subtract(
        const Duration(minutes: 10),
      );
      deps.apiClient.dio.httpClientAdapter = _FakeHttpAdapter(
        (options) async => _jsonBody({
          'statusCode': 200,
          'payload': {
            'paymentId': 'pay-1',
            'orderId': 'ord-1',
            'orderNumber': 'MA-1',
            'orderStatus': 'PAYMENT_PENDING',
            'paymentStatus': 'PENDING',
            'amount': 10,
            'currency': 'USD',
            'qrPayload': '',
            'expiresAt': serverNow
                .add(const Duration(minutes: 5))
                .toIso8601String(),
          },
        }, 200)..headers['date'] = [HttpDate.format(serverNow)],
      );

      final controller = deps.createKhqrPaymentController();
      addTearDown(controller.dispose);
      await controller.initiate(orderId: 'ord-1');
      expect(controller.payment, isNotNull);
      expect(controller.isExpired, isFalse);
      expect(controller.remainingTime.inSeconds, closeTo(300, 3));
    });

    test('retries once after 401 when session refresh succeeds', () async {
      var token = 'expired-token';
      var calls = 0;
      var refreshCalls = 0;

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls++;
        if (options.headers['Authorization'] == 'Bearer expired-token') {
          return _jsonBody(
            {
              'statusCode': 401,
              'error': 'UNAUTHORIZED',
              'message': 'Expired token',
            },
            401,
          );
        }
        return _jsonBody({'statusCode': 200, 'payload': 'ok'}, 200);
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
        accessTokenProvider: () => token,
        sessionRefresher: () async {
          refreshCalls++;
          token = 'fresh-token';
          return true;
        },
      );

      final res = await client.get('/orders');
      expect(res['payload'], 'ok');
      expect(calls, 2);
      expect(refreshCalls, 1);
    });

    test('maps backend ErrorResponse into typed ApiException', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonBody(
          {
            'statusCode': 409,
            'error': 'CONFLICT',
            'message': 'Cannot delete default address',
            'path': '/api/v1/address/1',
          },
          409,
        );
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
      );

      await expectLater(
        () => client.delete('/address/1'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isConflict, 'isConflict', isTrue)
              .having((e) => e.message, 'message', 'Cannot delete default address'),
        ),
      );
    });

    test('concurrent 401 responses share a single refresh call and retry', () async {
      var token = 'expired-token';
      var refreshCalls = 0;

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        if (options.headers['Authorization'] == 'Bearer expired-token') {
          return _jsonBody(
            {
              'statusCode': 401,
              'error': 'UNAUTHORIZED',
              'message': 'Expired token',
            },
            401,
          );
        }
        return _jsonBody(
          {'statusCode': 200, 'payload': options.path},
          200,
        );
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
        accessTokenProvider: () => token,
        sessionRefresher: () async {
          refreshCalls++;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          token = 'fresh-token';
          return true;
        },
      );

      final results = await Future.wait([
        client.get('/orders'),
        client.get('/cart'),
      ]);

      expect(refreshCalls, 1);
      expect(results[0]['payload'], '/orders');
      expect(results[1]['payload'], '/cart');
    });

    test('second 401 after refresh stops after one retry', () async {
      var calls = 0;
      var refreshCalls = 0;

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls++;
        return _jsonBody(
          {
            'statusCode': 401,
            'error': 'UNAUTHORIZED',
            'message': 'Still unauthorized',
          },
          401,
        );
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
        accessTokenProvider: () => 'always-bad-token',
        sessionRefresher: () async {
          refreshCalls++;
          return true;
        },
      );

      await expectLater(
        () => client.get('/users/me'),
        throwsA(isA<ApiException>().having((e) => e.isUnauthorized, '401', isTrue)),
      );
      expect(calls, 2);
      expect(refreshCalls, 1);
    });

    test('throwing sessionRefresher falls back cleanly to 401 ApiException', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonBody(
          {
            'statusCode': 401,
            'error': 'UNAUTHORIZED',
            'message': 'Token expired',
          },
          401,
        );
      });

      final client = ApiClient(
        config: AppConfig.resolve(isAndroid: false),
        dio: dio,
        accessTokenProvider: () => 'expired-token',
        sessionRefresher: () async => throw StateError('refresh backend down'),
      );

      await expectLater(
        () => client.get('/orders'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)
              .having((e) => e.message, 'message', 'Token expired'),
        ),
      );
    });
  });
}
