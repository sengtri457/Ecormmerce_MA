import 'dart:async';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  String? lastSignUpFullName;
  bool failSignOut = false;
  bool cancelGoogleSignIn = false;
  Object? googleSignInError;
  final _controller = StreamController<AuthSessionUser?>.broadcast();

  void emitAuthState(AuthSessionUser? user) {
    _user = user;
    _controller.add(user);
  }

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
  Future<AuthSessionUser?> signInWithGoogle() async {
    if (googleSignInError != null) {
      throw googleSignInError!;
    }
    if (cancelGoogleSignIn) {
      return null;
    }
    _user = const AuthSessionUser(
      id: 'uid-google',
      email: 'google@example.com',
      fullName: 'Google User',
      avatarUrl: 'https://lh3.googleusercontent.com/a/photo',
    );
    _controller.add(_user);
    return _user;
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
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    if (failSignOut) {
      throw Exception('Network error revoking token');
    }
    _user = null;
    _controller.add(null);
  }
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  Map<String, UserProfile> profilesById = {};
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

  String? nextUserId;

  @override
  Future<UserProfile> getCurrentUserProfile() async {
    if (nextUserId != null && profilesById.containsKey(nextUserId)) {
      return profilesById[nextUserId]!;
    }
    return profile;
  }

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

    test('signOut clears local session even when repository signOut throws', () async {
      final authRepo = _FakeAuthRepo();
      final userRepo = _FakeUserRepo();
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      await controller.signIn(
        email: 'dara@example.com',
        password: 'password123',
      );
      expect(controller.isLoggedIn, isTrue);
      expect(controller.userProfile, isNotNull);

      authRepo.failSignOut = true;
      await controller.signOut();

      expect(controller.isLoggedIn, isFalse);
      expect(controller.userProfile, isNull);
      expect(controller.errorMessage, isNull);
      controller.dispose();
    });

    test('stream-driven account switch reloads profile for new user and notifies listeners', () async {
      final authRepo = _FakeAuthRepo();
      final userRepo = _FakeUserRepo()
        ..profilesById = {
          'user-a': UserProfile(
            id: 'user-a',
            fullName: 'Alice One',
            email: 'alice@example.com',
            avatarUrl: '',
            tier: 'Member',
            ordersCount: 1,
            wishlistCount: 0,
          ),
          'user-b': UserProfile(
            id: 'user-b',
            fullName: 'Bob Two',
            email: 'bob@example.com',
            avatarUrl: '',
            tier: 'VIP',
            ordersCount: 3,
            wishlistCount: 1,
          ),
        };
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      final notifications = <String?>[];
      controller.addListener(() {
        notifications.add(controller.userProfile?.fullName);
      });

      userRepo.nextUserId = 'user-a';
      authRepo.emitAuthState(
        const AuthSessionUser(id: 'user-a', email: 'alice@example.com'),
      );
      await pumpEventQueue();
      expect(controller.userProfile?.fullName, 'Alice One');

      // Direct switch from User A -> User B without intermediate signOut event
      userRepo.nextUserId = 'user-b';
      authRepo.emitAuthState(
        const AuthSessionUser(id: 'user-b', email: 'bob@example.com'),
      );
      await pumpEventQueue();

      expect(controller.sessionUser?.id, 'user-b');
      expect(controller.userProfile?.fullName, 'Bob Two');
      expect(controller.userProfile?.tier, 'VIP');
      expect(notifications, contains(null));
      expect(notifications.last, 'Bob Two');
      controller.dispose();
    });

    test('signInWithGoogle hydrates Google profile and sets logged-in state', () async {
      final authRepo = _FakeAuthRepo();
      final userRepo = _FakeUserRepo()
        ..profile = UserProfile(
          id: 'uid-google',
          fullName: 'Google User',
          email: 'google@example.com',
          avatarUrl: 'https://lh3.googleusercontent.com/a/photo',
          tier: 'Member',
          authProvider: 'GOOGLE',
          linkedProviders: const ['GOOGLE'],
          ordersCount: 0,
          wishlistCount: 0,
        );
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      final ok = await controller.signInWithGoogle();

      expect(ok, isTrue);
      expect(controller.isLoggedIn, isTrue);
      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, isNull);
      expect(controller.userProfile?.authProvider, 'GOOGLE');
      expect(controller.userProfile?.linkedProviders, ['GOOGLE']);
      expect(controller.userProfile?.hasPasswordLogin, isFalse);
      controller.dispose();
    });

    test('signInWithGoogle cancellation returns false without error', () async {
      final authRepo = _FakeAuthRepo()..cancelGoogleSignIn = true;
      final userRepo = _FakeUserRepo();
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      final ok = await controller.signInWithGoogle();

      expect(ok, isFalse);
      expect(controller.isLoggedIn, isFalse);
      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, isNull);
      controller.dispose();
    });

    test('signInWithGoogle error surfaces message and clears loading state', () async {
      final authRepo = _FakeAuthRepo()
        ..googleSignInError = StateError('Google Sign-In is not configured.');
      final userRepo = _FakeUserRepo();
      final controller = AuthController(
        authRepository: authRepo,
        userRepository: userRepo,
      );

      final ok = await controller.signInWithGoogle();

      expect(ok, isFalse);
      expect(controller.isLoggedIn, isFalse);
      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, 'Google Sign-In is not configured.');
      controller.dispose();
    });
  });
}
