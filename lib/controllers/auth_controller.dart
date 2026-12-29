import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/network/api_envelope.dart';
import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_repository.dart';

class AuthController extends ChangeNotifier {
  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  StreamSubscription<AuthSessionUser?>? _authSub;

  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isDisposed = false;
  bool _isPasswordRecovery = false;
  bool _hasLinkError = false;
  AuthSessionUser? _sessionUser;
  UserProfile? _userProfile;
  String? _errorMessage;

  AuthController({
    required AuthRepository authRepository,
    required UserRepository userRepository,
  }) : _authRepository = authRepository,
       _userRepository = userRepository {
    _sessionUser = _authRepository.currentUser;
    _authSub = _authRepository.authStateChanges.listen(
      _onAuthStateChanged,
      onError: _onAuthStateError,
    );
  }

  void _onAuthStateError(Object error) {
    // Anything else is a background session refresh, which is tried again.
    if (_isDisposed || error is! AuthLinkException) return;
    _hasLinkError = true;
    _safeNotify();
  }

  /// True once after a password reset link opened the app.
  bool takePasswordRecovery() {
    final taken = _isPasswordRecovery;
    _isPasswordRecovery = false;
    return taken;
  }

  /// True once after an email link did not work.
  bool takeLinkError() {
    final taken = _hasLinkError;
    _hasLinkError = false;
    return taken;
  }

  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _sessionUser != null;
  AuthSessionUser? get sessionUser => _sessionUser;
  UserProfile? get userProfile => _userProfile;
  String? get errorMessage => _errorMessage;

  Future<void> _onAuthStateChanged(AuthSessionUser? user) async {
    if (_isDisposed) return;
    if (user?.isPasswordRecovery ?? false) _isPasswordRecovery = true;
    final previousId = _sessionUser?.id;
    _sessionUser = user;
    if (user == null) {
      _userProfile = null;
      _safeNotify();
      return;
    }
    if (user.id != previousId || _userProfile == null) {
      if (user.id != previousId) {
        _userProfile = null;
      }
      _safeNotify();
      await _safeRefreshProfile();
      if (_isDisposed || _sessionUser?.id != user.id) return;
      _safeNotify();
    } else {
      _safeNotify();
    }
  }

  Future<void> restoreSession() async {
    _sessionUser = _authRepository.currentUser;
    if (_sessionUser != null) {
      await _safeRefreshProfile();
    } else {
      _userProfile = null;
    }
    if (_isDisposed) return;
    _isInitialized = true;
    _safeNotify();
  }

  Future<bool> signIn({required String email, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final user = await _authRepository.signInWithPassword(
        email: email,
        password: password,
      );
      if (_isDisposed) return false;
      _sessionUser = user;
      await _safeRefreshProfile();
      if (_isDisposed) return false;
      _isInitialized = true;
      return true;
    } catch (e) {
      if (_isDisposed) return false;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final user = await _authRepository.signInWithGoogle();
      if (_isDisposed) return false;
      if (user == null) {
        // User cancelled the picker or Web OAuth redirect is underway.
        return false;
      }
      _sessionUser = user;
      await _safeRefreshProfile();
      if (_isDisposed || _sessionUser?.id != user.id) return false;
      _isInitialized = true;
      return true;
    } catch (e) {
      if (_isDisposed) return false;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<AuthSignUpResult?> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final result = await _authRepository.signUp(
        fullName: fullName,
        email: email,
        password: password,
      );
      if (_isDisposed) return null;
      _sessionUser = result.user;
      if (_sessionUser != null) {
        await _safeRefreshProfile();
        if (_isDisposed) return null;
      }
      _isInitialized = true;
      return result;
    } catch (e) {
      if (_isDisposed) return null;
      _errorMessage = _formatError(e);
      return null;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<bool> resetPassword(String email) =>
      _run(() => _authRepository.resetPasswordForEmail(email));

  Future<bool> updatePassword(String password) =>
      _run(() => _authRepository.updatePassword(password));

  Future<bool> _run(Future<void> Function() request) async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      await request();
      if (_isDisposed) return false;
      return true;
    } catch (e) {
      if (_isDisposed) return false;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<bool> refreshProfile() async {
    if (!isLoggedIn || _isDisposed) return false;
    final requestUserId = _sessionUser?.id;
    try {
      final profile = await _userRepository.getCurrentUserProfile();
      if (_isDisposed || _sessionUser?.id != requestUserId) return false;
      _userProfile = profile;
      _errorMessage = null;
      _safeNotify();
      return true;
    } catch (e) {
      if (_isDisposed || _sessionUser?.id != requestUserId) return false;
      _errorMessage = _formatError(e);
      _safeNotify();
      return false;
    }
  }

  Future<bool> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    final requestUserId = _sessionUser?.id;
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final profile = await _userRepository.updateCurrentUserProfile(
        fullName: fullName,
        phoneNumber: phoneNumber,
        avatarUrl: avatarUrl,
      );
      if (_isDisposed || _sessionUser?.id != requestUserId) return false;
      _userProfile = profile;
      return true;
    } catch (e) {
      if (_isDisposed || _sessionUser?.id != requestUserId) return false;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  /// Cannot be undone. Signs out when it worked.
  Future<bool> deleteAccount() => _run(() async {
    await _userRepository.deleteCurrentUser();
    await signOut();
  });

  Future<void> signOut() async {
    try {
      await _authRepository.signOut();
    } catch (_) {
      // Always clear local session even if remote revoke fails.
    } finally {
      _sessionUser = null;
      _userProfile = null;
      _errorMessage = null;
      _safeNotify();
    }
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _safeRefreshProfile() async {
    final requestUserId = _sessionUser?.id;
    try {
      final profile = await _userRepository.getCurrentUserProfile();
      if (_isDisposed || _sessionUser?.id != requestUserId) return;
      _userProfile = profile;
    } catch (e) {
      if (_isDisposed || _sessionUser?.id != requestUserId) return;
      // Keep authenticated session if profile endpoint temporarily fails; surface fallback.
      _userProfile ??= _sessionUser == null
          ? null
          : UserProfile(
              id: _sessionUser!.id,
              fullName: _sessionUser!.fullName ?? _sessionUser!.email,
              email: _sessionUser!.email,
              avatarUrl: _sessionUser!.avatarUrl ?? '',
              tier: 'Member',
              ordersCount: 0,
              wishlistCount: 0,
            );
      _errorMessage = _formatError(e);
    }
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    if (error is AuthRetryableFetchException) {
      return ApiException.connectionMessage;
    }
    if (error is AuthException) return error.message;
    if (error is PlatformException) {
      final message = error.message?.trim() ?? '';
      return message.isNotEmpty
          ? message
          : 'Unable to complete sign-in. Please try again.';
    }
    if (error is StateError) return error.message;
    return error.toString();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authSub?.cancel();
    super.dispose();
  }
}
