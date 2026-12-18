import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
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
  });
}
