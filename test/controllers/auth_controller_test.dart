import 'dart:async';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  String? lastSignUpFullName;
  final _controller = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => _user == null ? null : 'fake-jwt';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _controller.stream;

  @override
  Future<bool> refreshSession() async => _user != null;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthSessionUser(id: 'uid-1', email: email, fullName: 'Dara Sok');
    _controller.add(_user);
    return _user!;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    lastSignUpFullName = fullName;
    _user = AuthSessionUser(id: 'uid-2', email: email, fullName: fullName);
    _controller.add(_user);
    return AuthSignUpResult(user: _user, requiresEmailConfirmation: false);
  }

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _controller.add(null);
  }
}

class _FakeUserRepo implements UserRepository {
  UserProfile profile = UserProfile(
    id: 'uid-1',
    fullName: 'Dara Sok',
    email: 'dara@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 1,
    wishlistCount: 2,
    addressesCount: 1,
  );

  @override
  Future<UserProfile> getCurrentUserProfile() async => profile;

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    profile = profile.copyWith(
      fullName: fullName ?? profile.fullName,
      phoneNumber: phoneNumber ?? profile.phoneNumber,
      avatarUrl: avatarUrl ?? profile.avatarUrl,
    );
    return profile;
  }
}

void main() {
  group('AuthController', () {
    test('signIn provisions/loads profile and signOut clears state', () async {
      final authRepo = _FakeAuthRepo();
      final userRepo = _FakeUserRepo();
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      final ok = await controller.signIn(
        email: 'dara@example.com',
        password: 'password123',
      );

      expect(ok, isTrue);
      expect(controller.isLoggedIn, isTrue);
      expect(controller.userProfile?.fullName, 'Dara Sok');

      await controller.signOut();
      expect(controller.isLoggedIn, isFalse);
      expect(controller.userProfile, isNull);
    });

    test('signUp passes fullName metadata and loads profile', () async {
      final authRepo = _FakeAuthRepo();
      final userRepo = _FakeUserRepo();
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      final res = await controller.signUp(
        fullName: '  Sok Dara ',
        email: 'dara@example.com',
        password: 'Password1!',
      );

      expect(res, isNotNull);
      expect(authRepo.lastSignUpFullName, '  Sok Dara ');
      expect(controller.isLoggedIn, isTrue);
    });
  });
}
