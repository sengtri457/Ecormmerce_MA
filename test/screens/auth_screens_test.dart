import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();
  bool signInCalled = false;
  bool signUpCalled = false;

  @override
  String? get currentAccessToken => _user == null ? null : 'jwt';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _ctrl.stream;

  @override
  Future<bool> refreshSession() async => false;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    signInCalled = true;
    _user = AuthSessionUser(id: '1', email: email);
    return _user!;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    signUpCalled = true;
    return const AuthSignUpResult(user: null, requiresEmailConfirmation: true);
  }

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<AuthSessionUser?> signInWithGoogle() async => null;

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    _user = null;
  }
}

class _TestUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: '1',
    fullName: 'Test User',
    email: 'test@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 0,
    wishlistCount: 0,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

void main() {
  testWidgets('SignInScreen validates empty inputs before calling AuthRepository', (
    tester,
  ) async {
    final authRepo = _TestAuthRepo();
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: authRepo,
      userRepository: _TestUserRepo(),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: SignInScreen()),
      ),
    );

    await tester.tap(find.text('Sign in').last);
    await tester.pump();

    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
    expect(authRepo.signInCalled, isFalse);
  });

  testWidgets('SignUpScreen validates matching passwords and terms', (
    tester,
  ) async {
    final authRepo = _TestAuthRepo();
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: authRepo,
      userRepository: _TestUserRepo(),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: SignUpScreen()),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Dara Sok');
    await tester.enterText(find.byType(TextFormField).at(1), 'dara@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'Password123');
    await tester.enterText(find.byType(TextFormField).at(3), 'Mismatch123');

    await tester.ensureVisible(find.text('Create account').last);
    await tester.tap(find.text('Create account').last);
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(authRepo.signUpCalled, isFalse);
  });
}
