import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/address_repository.dart';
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

Map<String, dynamic> _addrJson({String id = 'addr-1', bool isDefault = true}) => {
  'id': id,
  'label': 'Home',
  'recipientName': 'Sok Dara',
  'phone': '+85512345678',
  'street': 'Street 271',
  'city': 'Phnom Penh',
  'country': 'Cambodia',
  'postalCode': '12000',
  'default': isDefault,
};

void main() {
  group('RemoteAddressRepository', () {
    test('calls all 6 CRUD endpoints with "isDefault" request key', () async {
      final calls = <String>[];
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        calls.add('${options.method} ${options.path}');
        if (options.method == 'GET' && options.path == '/address') {
          return _jsonBody({
            'statusCode': 200,
            'payload': [_addrJson()],
          }, 200);
        }
        if (options.method == 'POST' && options.path == '/address') {
          final body = Map<String, dynamic>.from(options.data as Map);
          expect(body['isDefault'], isTrue);
          expect(body.containsKey('default'), isFalse);
          expect(body['recipientName'], 'Sok Dara');
          expect(body['phone'], '+85512345678');
          return _jsonBody({'statusCode': 201, 'payload': _addrJson()}, 201);
        }
        if (options.method == 'PUT' && options.path == '/address/addr-1') {
          final body = Map<String, dynamic>.from(options.data as Map);
          expect(body['isDefault'], isFalse);
          expect(body.containsKey('default'), isFalse);
          return _jsonBody({
            'statusCode': 200,
            'payload': _addrJson(isDefault: false),
          }, 200);
        }
        if (options.method == 'PATCH' &&
            options.path == '/address/addr-1/default') {
          return ResponseBody.fromString('', 204);
        }
        if (options.method == 'DELETE' && options.path == '/address/addr-1') {
          return ResponseBody.fromString('', 204);
        }
        return _jsonBody({'statusCode': 200, 'payload': _addrJson()}, 200);
      });

      final repo = RemoteAddressRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );
      final draft = UserAddress(
        id: 'addr-1',
        label: 'Home',
        recipientName: 'Sok Dara',
        phone: '+85512345678',
        street: 'Street 271',
        city: 'Phnom Penh',
        country: 'Cambodia',
        postalCode: '12000',
        isDefault: true,
      );

      final list = await repo.getAddresses();
      expect(list.single.isDefault, isTrue);
      expect((await repo.getAddressById('addr-1')).id, 'addr-1');
      expect((await repo.createAddress(draft)).id, 'addr-1');
      expect(
        (await repo.updateAddress('addr-1', draft.copyWith(isDefault: false)))
            .isDefault,
        isFalse,
      );
      await repo.setDefaultAddress('addr-1');
      await repo.deleteAddress('addr-1');

      expect(calls, [
        'GET /address',
        'GET /address/addr-1',
        'POST /address',
        'PUT /address/addr-1',
        'PATCH /address/addr-1/default',
        'DELETE /address/addr-1',
      ]);
    });

    test('deleteAddress surfaces 409 Conflict as ApiException', () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
      dio.httpClientAdapter = _FakeHttpAdapter((options) async {
        return _jsonBody({
          'statusCode': 409,
          'error': 'CONFLICT',
          'message':
              'Please set another address as default before deleting this address.',
        }, 409);
      });

      final repo = RemoteAddressRepository(
        ApiClient(config: AppConfig.resolve(isAndroid: false), dio: dio),
      );

      expect(
        () => repo.deleteAddress('addr-1'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isConflict, 'isConflict', isTrue)
              .having(
                (e) => e.message,
                'message',
                'Please set another address as default before deleting this address.',
              ),
        ),
      );
    });
  });
}
