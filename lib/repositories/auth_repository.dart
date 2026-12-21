import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthSessionUser {
  final String id;
  final String email;
  final String? fullName;

  const AuthSessionUser({
    required this.id,
    required this.email,
    this.fullName,
  });
}

class AuthSignUpResult {
  final AuthSessionUser? user;
  final bool requiresEmailConfirmation;

  const AuthSignUpResult({
    required this.user,
    required this.requiresEmailConfirmation,
  });
}

abstract class AuthRepository {
  String? get currentAccessToken;
  AuthSessionUser? get currentUser;
  Stream<AuthSessionUser?> get authStateChanges;

  Future<bool> refreshSession();
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  });
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  });
  Future<void> resetPasswordForEmail(String email);
  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _client;

  SupabaseAuthRepository(this._client);

  @override
  String? get currentAccessToken => _client.auth.currentSession?.accessToken;

  @override
  AuthSessionUser? get currentUser {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  @override
  Stream<AuthSessionUser?> get authStateChanges =>
      _client.auth.onAuthStateChange.map((state) {
        final user = state.session?.user;
        return user == null ? null : _mapUser(user);
      });

  @override
  Future<bool> refreshSession() async {
    try {
      final response = await _client.auth.refreshSession();
      return response.session != null;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final user = response.user ?? response.session?.user;
    if (user == null) {
      throw const AuthException('Sign in failed: no active user returned.');
    }
    return _mapUser(user);
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'full_name': fullName.trim()},
    );
    final sessionUser = response.session?.user;
    return AuthSignUpResult(
      user: sessionUser != null ? _mapUser(sessionUser) : null,
      requiresEmailConfirmation: response.session == null,
    );
  }

  @override
  Future<void> resetPasswordForEmail(String email) {
    return _client.auth.resetPasswordForEmail(email.trim());
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  AuthSessionUser _mapUser(User user) {
    final meta = user.userMetadata;
    final fullName = meta?['full_name']?.toString() ?? meta?['name']?.toString();
    return AuthSessionUser(
      id: user.id,
      email: user.email ?? '',
      fullName: fullName,
    );
  }
}

class NoOpAuthRepository implements AuthRepository {
  @override
  String? get currentAccessToken => null;

  @override
  AuthSessionUser? get currentUser => null;

  @override
  Stream<AuthSessionUser?> get authStateChanges => const Stream.empty();

  @override
  Future<bool> refreshSession() async => false;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) {
    throw StateError(
      'Supabase is not configured. Set SUPABASE_URL and SUPABASE_ANON_KEY in .env (run with --dart-define-from-file=.env) or pass them via --dart-define.',
    );
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) {
    throw StateError(
      'Supabase is not configured. Set SUPABASE_URL and SUPABASE_ANON_KEY in .env (run with --dart-define-from-file=.env) or pass them via --dart-define.',
    );
  }

  @override
  Future<void> resetPasswordForEmail(String email) {
    throw StateError(
      'Supabase is not configured. Set SUPABASE_URL and SUPABASE_ANON_KEY in .env (run with --dart-define-from-file=.env) or pass them via --dart-define.',
    );
  }

  @override
  Future<void> signOut() async {}
}
