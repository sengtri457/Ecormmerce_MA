import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/user_profile.dart';

abstract class AddressRepository {
  Future<List<UserAddress>> getAddresses();

  Future<UserAddress> getAddressById(String addressId);

  Future<UserAddress> createAddress(UserAddress address);

  Future<UserAddress> updateAddress(String addressId, UserAddress address);

  Future<void> deleteAddress(String addressId);

  Future<void> setDefaultAddress(String addressId);
}

class RemoteAddressRepository implements AddressRepository {
  final ApiClient _apiClient;

  RemoteAddressRepository(this._apiClient);

  @override
  Future<List<UserAddress>> getAddresses() async {
    final json = await _apiClient.get('/address');
    final envelope = SuccessResponse<List<UserAddress>>.fromJson(
      json,
      (raw) => (raw as List? ?? const [])
          .whereType<Map>()
          .map((e) => UserAddress.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
    return envelope.payload;
  }

  @override
  Future<UserAddress> getAddressById(String addressId) async {
    final json = await _apiClient.get('/address/$addressId');
    final envelope = SuccessResponse<UserAddress>.fromJson(
      json,
      (raw) => UserAddress.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<UserAddress> createAddress(UserAddress address) async {
    final json = await _apiClient.post(
      '/address',
      data: address.toRequestJson(),
    );
    final envelope = SuccessResponse<UserAddress>.fromJson(
      json,
      (raw) => UserAddress.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<UserAddress> updateAddress(
    String addressId,
    UserAddress address,
  ) async {
    final json = await _apiClient.put(
      '/address/$addressId',
      data: address.toRequestJson(),
    );
    final envelope = SuccessResponse<UserAddress>.fromJson(
      json,
      (raw) => UserAddress.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<void> deleteAddress(String addressId) async {
    await _apiClient.delete('/address/$addressId');
  }

  @override
  Future<void> setDefaultAddress(String addressId) async {
    await _apiClient.patch('/address/$addressId/default');
  }
}
