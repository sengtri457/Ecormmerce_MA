import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/user_profile.dart';

abstract class UserRepository {
  Future<UserProfile> getCurrentUserProfile();
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  });
  Future<void> deleteCurrentUser();
}

class RemoteUserRepository implements UserRepository {
  final ApiClient _apiClient;

  RemoteUserRepository(this._apiClient);

  @override
  Future<void> deleteCurrentUser() => _apiClient.delete('/users/me');

  @override
  Future<UserProfile> getCurrentUserProfile() async {
    final json = await _apiClient.get('/users/me');
    final envelope = SuccessResponse<UserProfile>.fromJson(
      json,
      (raw) => UserProfile.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    final payload = <String, dynamic>{
      if (fullName != null) 'fullName': fullName.trim(),
      if (phoneNumber != null) 'phoneNumber': phoneNumber.trim(),
      if (avatarUrl != null) 'avatarUrl': avatarUrl.trim(),
    };
    final json = await _apiClient.put('/users/me', data: payload);
    final envelope = SuccessResponse<UserProfile>.fromJson(
      json,
      (raw) => UserProfile.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }
}
