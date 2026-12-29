import 'dart:async';
import 'dart:io' show HttpDate;
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import 'api_envelope.dart';

typedef AccessTokenProvider = FutureOr<String?> Function();
typedef SessionRefresher = Future<bool> Function();

class ApiClient {
  final Dio _dio;
  final Uuid _uuid = const Uuid();
  AccessTokenProvider? _accessTokenProvider;
  SessionRefresher? _sessionRefresher;
  Future<bool>? _inFlightRefresh;
  Duration _serverOffset = Duration.zero;

  ApiClient({
    required AppConfig config,
    Dio? dio,
    AccessTokenProvider? accessTokenProvider,
    SessionRefresher? sessionRefresher,
  }) : _accessTokenProvider = accessTokenProvider,
       _sessionRefresher = sessionRefresher,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: config.apiBaseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               headers: const {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
               },
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          options.headers['X-Request-ID'] ??= _uuid.v4();
          final token = await _accessTokenProvider?.call();
          if (token != null && token.trim().isNotEmpty) {
            options.headers['Authorization'] = 'Bearer ${token.trim()}';
          }
          handler.next(options);
        },
        onResponse: (response, handler) {
          _syncServerTime(response);
          handler.next(response);
        },
        onError: (error, handler) async {
          _syncServerTime(error.response);
          final status = error.response?.statusCode;
          final alreadyRetried = error.requestOptions.extra['_retried401'] == true;
          if (status == 401 && !alreadyRetried && _sessionRefresher != null) {
            final refreshed = await _refreshSingleFlight();
            if (refreshed) {
              final nextToken = await _accessTokenProvider?.call();
              if (nextToken != null && nextToken.trim().isNotEmpty) {
                final retryOptions = error.requestOptions;
                retryOptions.extra['_retried401'] = true;
                retryOptions.headers['Authorization'] =
                    'Bearer ${nextToken.trim()}';
                try {
                  final response = await _dio.fetch<dynamic>(retryOptions);
                  handler.resolve(response);
                  return;
                } on DioException catch (retryError) {
                  handler.next(retryError);
                  return;
                }
              }
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  Dio get dio => _dio;

  /// The current time by the server's clock, because the phone's can be wrong.
  DateTime serverNow() => DateTime.now().add(_serverOffset);

  // shortcut: browsers hide this header, so web uses its own clock. Add Date to
  // the backend's exposed CORS headers if web needs it.
  void _syncServerTime(Response<dynamic>? response) {
    final header = response?.headers.value('date');
    if (header == null) return;
    try {
      final offset = HttpDate.parse(header).difference(DateTime.now());
      // Small differences are only network delay and would make countdowns jump.
      if ((offset - _serverOffset).abs() > const Duration(seconds: 5)) {
        _serverOffset = offset;
      }
    } catch (_) {
      // An unreadable date must not fail the request.
    }
  }

  void updateAuthCallbacks({
    AccessTokenProvider? accessTokenProvider,
    SessionRefresher? sessionRefresher,
  }) {
    _accessTokenProvider = accessTokenProvider;
    _sessionRefresher = sessionRefresher;
  }

  Future<bool> _refreshSingleFlight() async {
    final existing = _inFlightRefresh;
    if (existing != null) return existing;
    final refresher = _sessionRefresher;
    if (refresher == null) return false;
    final future = () async {
      try {
        return await refresher();
      } catch (_) {
        return false;
      }
    }().whenComplete(() {
      _inFlightRefresh = null;
    });
    _inFlightRefresh = future;
    return future;
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) => _request(
    () => _dio.get<dynamic>(
      path,
      queryParameters: queryParameters,
      options: headers != null ? Options(headers: headers) : null,
    ),
  );

  Future<Map<String, dynamic>> post(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) => _request(
    () => _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: headers != null ? Options(headers: headers) : null,
    ),
  );

  Future<Map<String, dynamic>> put(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) => _request(
    () => _dio.put<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: headers != null ? Options(headers: headers) : null,
    ),
  );

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) => _request(
    () => _dio.patch<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: headers != null ? Options(headers: headers) : null,
    ),
  );

  Future<Map<String, dynamic>> delete(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) => _request(
    () => _dio.delete<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: headers != null ? Options(headers: headers) : null,
    ),
  );

  Future<Map<String, dynamic>> _request(
    Future<Response<dynamic>> Function() send,
  ) async {
    try {
      final response = await send();
      final body = response.data;
      if (body is Map<String, dynamic>) {
        return body;
      }
      if (body is Map) {
        return Map<String, dynamic>.from(body);
      }
      return <String, dynamic>{
        'statusCode': response.statusCode ?? 200,
        'message': '',
        'payload': body,
      };
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  ApiException _mapDioException(DioException e) {
    final response = e.response;
    if (response != null) {
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return ApiException.fromJson(
          data,
          fallbackStatusCode: response.statusCode,
        );
      }
      if (data is Map) {
        return ApiException.fromJson(
          Map<String, dynamic>.from(data),
          fallbackStatusCode: response.statusCode,
        );
      }
      return ApiException(
        statusCode: response.statusCode ?? 500,
        errorCode: 'HTTP_${response.statusCode ?? 500}',
        message: response.statusMessage ?? e.message ?? 'Request failed',
      );
    }

    // Dio's own message is written for developers.
    return const ApiException(
      statusCode: 0,
      errorCode: 'NETWORK_ERROR',
      message: ApiException.connectionMessage,
    );
  }
}
