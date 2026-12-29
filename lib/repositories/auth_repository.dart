import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/network/api_envelope.dart';

class AuthSessionUser {
  final String id;
  final String email;
  final String? fullName;
  final String? avatarUrl;

  /// Signed in by a password reset link, so a new password comes next.
  final bool isPasswordRecovery;

  const AuthSessionUser({
    required this.id,
    required this.email,
    this.fullName,
    this.avatarUrl,
    this.isPasswordRecovery = false,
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

/// An email link that is expired, used, or opened on another device.
class AuthLinkException implements Exception {
  const AuthLinkException();
}

abstract class AuthRepository {
  String? get currentAccessToken;
  AuthSessionUser? get currentUser;

  /// Emits an [AuthLinkException] error when an email link does not work.
  Stream<AuthSessionUser?> get authStateChanges;

  Future<bool> refreshSession();
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  });
  Future<AuthSessionUser?> signInWithGoogle();
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  });
  Future<void> resetPasswordForEmail(String email);
  Future<void> updatePassword(String password);
  Future<void> signOut();
}

class SupabaseAuthRepository implements AuthRepository {
  /// Also in AndroidManifest.xml, Info.plist and Supabase's redirect URLs.
  static const _appResetLink = 'clothesdev://reset-password';

  final SupabaseClient _client;
  final String _googleWebClientId;
  final GoogleSignIn Function(String serverClientId)? _googleSignInFactory;
  final bool _isWeb;
  final TargetPlatform _platform;
  GoogleSignIn? _googleSignIn;

  SupabaseAuthRepository(
    this._client, {
    String googleWebClientId = '',
    @visibleForTesting
    GoogleSignIn Function(String serverClientId)? googleSignInFactory,
    @visibleForTesting bool? isWebOverride,
    @visibleForTesting TargetPlatform? platformOverride,
  }) : _googleWebClientId = googleWebClientId.trim(),
       _googleSignInFactory = googleSignInFactory,
       _isWeb = isWebOverride ?? kIsWeb,
       _platform = platformOverride ?? defaultTargetPlatform;

  bool get _hasValidGoogleWebClientId =>
      _googleWebClientId.isNotEmpty &&
      !(_googleWebClientId.contains('<') && _googleWebClientId.contains('>'));

  GoogleSignIn _getOrCreateGoogleSignIn() {
    return _googleSignIn ??=
        _googleSignInFactory?.call(_googleWebClientId) ??
        GoogleSignIn(
          serverClientId: _googleWebClientId,
          scopes: const ['email', 'profile', 'openid'],
        );
  }

  @override
  String? get currentAccessToken => _client.auth.currentSession?.accessToken;

  @override
  AuthSessionUser? get currentUser {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  @override
  Stream<AuthSessionUser?> get authStateChanges => _client
      .auth
      .onAuthStateChange
      .map((state) {
        final user = state.session?.user;
        if (user == null) return null;
        return _mapUser(
          user,
          isPasswordRecovery: state.event == AuthChangeEvent.passwordRecovery,
        );
      })
      .handleError(
        (Object _) => throw const AuthLinkException(),
        test: _isLinkError,
      );

  static bool _isLinkError(Object? error) =>
      error is AuthException &&
      (error.code == 'access_denied' ||
          error.code == 'bad_code_verifier' ||
          (error.code?.startsWith('flow_state') ?? false) ||
          error.message.startsWith('Code verifier'));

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
  Future<AuthSessionUser?> signInWithGoogle() async {
    if (_isWeb) {
      final launched = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: Uri.base.origin,
      );
      if (!launched) {
        throw const AuthException(
          'Unable to open Google sign-in. Please allow redirects and try again.',
        );
      }
      // Supabase completes the PKCE redirect and emits the session on authStateChanges.
      return null;
    }

    if (_platform != TargetPlatform.android) {
      throw StateError('Google Sign-In is only supported on Android and Web.');
    }

    if (!_hasValidGoogleWebClientId) {
      throw StateError(
        'Google Sign-In is not configured. Set GOOGLE_WEB_CLIENT_ID in .env (run with --dart-define-from-file=.env).',
      );
    }

    try {
      final googleUser = await _getOrCreateGoogleSignIn().signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final idToken = googleAuth.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const AuthException(
          'Google Sign-In did not return an ID token.',
        );
      }

      final response = await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: googleAuth.accessToken,
      );
      final user = response.user ?? response.session?.user;
      if (user == null) {
        throw const AuthException(
          'Google sign-in failed: no active user returned.',
        );
      }
      return _mapUser(user);
    } on PlatformException catch (e) {
      if (e.code == GoogleSignIn.kSignInCanceledError) {
        return null;
      }
      if (e.code == GoogleSignIn.kNetworkError) {
        throw const AuthException(ApiException.connectionMessage);
      }
      if (kDebugMode) {
        debugPrint('[GoogleSignIn] PlatformException(${e.code}): ${e.message}');
      }
      throw const AuthException(
        'Unable to sign in with Google right now. Please try again.',
      );
    }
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
    return _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: kIsWeb ? Uri.base.origin : _appResetLink,
    );
  }

  @override
  Future<void> updatePassword(String password) =>
      _client.auth.updateUser(UserAttributes(password: password));

  @override
  Future<void> signOut() async {
    if (!_isWeb &&
        _platform == TargetPlatform.android &&
        _hasValidGoogleWebClientId) {
      try {
        await _getOrCreateGoogleSignIn().signOut();
      } catch (_) {
        // Always continue clearing the Supabase session.
      }
    }
    await _client.auth.signOut();
  }

  AuthSessionUser _mapUser(User user, {bool isPasswordRecovery = false}) {
    final meta = user.userMetadata;
    final fullName =
        meta?['full_name']?.toString() ?? meta?['name']?.toString();
    final rawAvatar =
        meta?['avatar_url']?.toString().trim() ??
        meta?['picture']?.toString().trim();
    final avatarUrl =
        rawAvatar != null &&
            rawAvatar.isNotEmpty &&
            rawAvatar.startsWith('https://')
        ? rawAvatar
        : null;
    return AuthSessionUser(
      id: user.id,
      email: user.email ?? '',
      fullName: fullName,
      avatarUrl: avatarUrl,
      isPasswordRecovery: isPasswordRecovery,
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
  Future<AuthSessionUser?> signInWithGoogle() {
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
  Future<void> updatePassword(String password) {
    throw StateError('Supabase is not configured.');
  }

  @override
  Future<void> signOut() async {}
}
