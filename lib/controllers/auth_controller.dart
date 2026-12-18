import 'dart:async';
import 'package:flutter/foundation.dart';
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
  AuthSessionUser? _sessionUser;
  UserProfile? _userProfile;
  String? _errorMessage;

  AuthController({
    required AuthRepository authRepository,
    required UserRepository userRepository,
  }) : _authRepository = authRepository,
       _userRepository = userRepository {
    _sessionUser = _authRepository.currentUser;
    _authSub = _authRepository.authStateChanges.listen(_onAuthStateChanged);
  }

  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _sessionUser != null;
  AuthSessionUser? get sessionUser => _sessionUser;
  UserProfile? get userProfile => _userProfile;
  String? get errorMessage => _errorMessage;

  Future<void> _onAuthStateChanged(AuthSessionUser? user) async {
    final previousId = _sessionUser?.id;
    _sessionUser = user;
    if (user == null) {
      _userProfile = null;
      notifyListeners();
      return;
    }
    if (user.id != previousId && _userProfile == null) {
      await _safeRefreshProfile();
    } else {
      notifyListeners();
    }
  }

  Future<void> restoreSession() async {
    _sessionUser = _authRepository.currentUser;
    if (_sessionUser != null) {
      await _safeRefreshProfile();
    } else {
      _userProfile = null;
    }
    _isInitialized = true;
    notifyListeners();
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _sessionUser = await _authRepository.signInWithPassword(
        email: email,
        password: password,
      );
      await _safeRefreshProfile();
      _isInitialized = true;
      return true;
    } catch (e) {
      _errorMessage = _formatError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<AuthSignUpResult?> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _authRepository.signUp(
        fullName: fullName,
        email: email,
        password: password,
      );
      _sessionUser = result.user;
      if (_sessionUser != null) {
        await _safeRefreshProfile();
      }
      _isInitialized = true;
      return result;
    } catch (e) {
      _errorMessage = _formatError(e);
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> resetPassword(String email) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _authRepository.resetPasswordForEmail(email);
      return true;
    } catch (e) {
      _errorMessage = _formatError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshProfile() async {
    if (!isLoggedIn) return;
    try {
      _userProfile = await _userRepository.getCurrentUserProfile();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = _formatError(e);
    }
    notifyListeners();
  }

  Future<bool> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      _userProfile = await _userRepository.updateCurrentUserProfile(
        fullName: fullName,
        phoneNumber: phoneNumber,
        avatarUrl: avatarUrl,
      );
      return true;
    } catch (e) {
      _errorMessage = _formatError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _authRepository.signOut();
    _sessionUser = null;
    _userProfile = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> _safeRefreshProfile() async {
    try {
      _userProfile = await _userRepository.getCurrentUserProfile();
    } catch (e) {
      // Keep authenticated session if profile endpoint temporarily fails; surface fallback.
      _userProfile ??= _sessionUser == null
          ? null
          : UserProfile(
              id: _sessionUser!.id,
              fullName: _sessionUser!.fullName ?? _sessionUser!.email,
              email: _sessionUser!.email,
              avatarUrl: '',
              tier: 'Member',
              ordersCount: 0,
              wishlistCount: 0,
            );
      _errorMessage = _formatError(e);
    }
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    if (error is AuthException) return error.message;
    if (error is StateError) return error.message;
    return error.toString();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}
