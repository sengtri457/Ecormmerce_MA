import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/user_profile.dart';
import '../repositories/address_repository.dart';
import 'auth_controller.dart';

class AddressController extends ChangeNotifier {
  final AddressRepository _addressRepository;
  final AuthController _authController;
  final bool _autoLoadOnAuth;

  List<UserAddress> _addresses = const [];
  bool _isLoading = false;
  bool _isMutating = false;
  bool _hasLoaded = false;
  bool _isDisposed = false;
  String? _errorMessage;
  int? _lastErrorStatusCode;
  String? _lastAuthUserId;

  AddressController({
    required AddressRepository addressRepository,
    required AuthController authController,
    bool autoLoadOnAuth = true,
  }) : _addressRepository = addressRepository,
       _authController = authController,
       _autoLoadOnAuth = autoLoadOnAuth {
    _lastAuthUserId = _authController.sessionUser?.id;
    _authController.addListener(_onAuthChanged);
  }

  List<UserAddress> get addresses => List.unmodifiable(_addresses);

  UserAddress? get defaultAddress {
    for (final address in _addresses) {
      if (address.isDefault) return address;
    }
    return _addresses.isNotEmpty ? _addresses.first : null;
  }

  UserAddress? findById(String id) {
    for (final address in _addresses) {
      if (address.id == id) return address;
    }
    return null;
  }

  bool get isLoading => _isLoading;
  bool get isMutating => _isMutating;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  int? get lastErrorStatusCode => _lastErrorStatusCode;
  bool get isConflictError => _lastErrorStatusCode == 409;

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void _onAuthChanged() {
    if (_isDisposed) return;
    if (!_authController.isLoggedIn) {
      final hadState =
          _addresses.isNotEmpty || _hasLoaded || _errorMessage != null;
      _resetState();
      _lastAuthUserId = null;
      if (hadState) {
        _safeNotify();
      }
      return;
    }

    final currentId = _authController.sessionUser?.id;
    if (currentId != _lastAuthUserId) {
      _lastAuthUserId = currentId;
      _resetState();
      _safeNotify();
      if (_autoLoadOnAuth) {
        unawaited(loadAddresses(refresh: true));
      }
    }
  }

  bool _isSessionValid(String? requestUserId) =>
      !_isDisposed &&
      _authController.isLoggedIn &&
      _authController.sessionUser?.id == requestUserId;

  void _resetState() {
    _addresses = const [];
    _isLoading = false;
    _isMutating = false;
    _hasLoaded = false;
    _errorMessage = null;
    _lastErrorStatusCode = null;
  }

  List<UserAddress> _sortDefaultFirst(List<UserAddress> list) {
    final defaults = list.where((a) => a.isDefault).toList();
    final others = list.where((a) => !a.isDefault).toList();
    return [...defaults, ...others];
  }

  Future<void> ensureLoaded() async {
    if (!_authController.isLoggedIn || _hasLoaded || _isLoading) return;
    await loadAddresses(refresh: true);
  }

  Future<void> loadAddresses({bool refresh = false}) async {
    if (!_authController.isLoggedIn) {
      _resetState();
      _safeNotify();
      return;
    }
    if (_isLoading) return;

    final requestUserId = _authController.sessionUser?.id;
    _isLoading = true;
    _errorMessage = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      final loaded = await _addressRepository.getAddresses();
      if (!_isSessionValid(requestUserId)) return;
      _addresses = _sortDefaultFirst(loaded);
      _hasLoaded = true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return;
      _captureError(e);
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<UserAddress?> createAddress(UserAddress address) async {
    if (!_authController.isLoggedIn) return null;

    final requestUserId = _authController.sessionUser?.id;
    _isMutating = true;
    _errorMessage = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      final created = await _addressRepository.createAddress(address);
      if (!_isSessionValid(requestUserId)) return null;
      final base = created.isDefault
          ? _addresses.map((a) => a.copyWith(isDefault: false)).toList()
          : List<UserAddress>.from(_addresses);
      base.add(created);
      _addresses = _sortDefaultFirst(base);
      _hasLoaded = true;
      return created;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return null;
      _captureError(e);
      return null;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<UserAddress?> updateAddress(
    String addressId,
    UserAddress address,
  ) async {
    if (!_authController.isLoggedIn) return null;

    final requestUserId = _authController.sessionUser?.id;
    _isMutating = true;
    _errorMessage = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      final updated = await _addressRepository.updateAddress(
        addressId,
        address,
      );
      if (!_isSessionValid(requestUserId)) return null;
      final next = _addresses.map((a) {
        if (a.id == addressId) return updated;
        if (updated.isDefault) return a.copyWith(isDefault: false);
        return a;
      }).toList();
      _addresses = _sortDefaultFirst(next);
      return updated;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return null;
      _captureError(e);
      return null;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> setDefaultAddress(String addressId) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prev = List<UserAddress>.from(_addresses);
    _addresses = _sortDefaultFirst(
      _addresses.map((a) => a.copyWith(isDefault: a.id == addressId)).toList(),
    );
    _isMutating = true;
    _errorMessage = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      await _addressRepository.setDefaultAddress(addressId);
      if (!_isSessionValid(requestUserId)) return false;
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _addresses = prev;
      _captureError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> deleteAddress(String addressId) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    _isMutating = true;
    _errorMessage = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      await _addressRepository.deleteAddress(addressId);
      if (!_isSessionValid(requestUserId)) return false;
      _addresses = _addresses.where((a) => a.id != addressId).toList();
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _captureError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  void _captureError(Object error) {
    if (error is ApiException) {
      _errorMessage = error.displayMessage;
      _lastErrorStatusCode = error.statusCode;
    } else {
      _errorMessage = error.toString();
      _lastErrorStatusCode = null;
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authController.removeListener(_onAuthChanged);
    super.dispose();
  }
}
