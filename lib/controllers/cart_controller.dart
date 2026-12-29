import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/cart_item.dart';
import '../models/promotion_validation.dart';
import '../repositories/cart_repository.dart';
import '../repositories/promotion_repository.dart';
import 'auth_controller.dart';
import 'wishlist_controller.dart';

class CartController extends ChangeNotifier {
  final CartRepository _cartRepository;
  final PromotionRepository _promotionRepository;
  final AuthController _authController;
  final WishlistController? _wishlistController;
  final bool _autoLoadOnAuth;

  CartModel _cart = const CartModel.empty();

  /// The last answer from the server. [_cart] runs ahead of it while changes
  /// are on their way, and falls back to it when they fail.
  CartModel? _confirmedCart;
  final Set<Object> _pendingChanges = {};
  final Map<String, int> _wantedQuantities = {};
  Future<void>? _lastRequest;
  PromotionValidation? _appliedPromo;

  /// Waits for an item to be selected, as there is no subtotal to check.
  String? _pausedPromoCode;
  bool _isPromoRecheck = false;
  String? _promoFeedbackMessage;
  bool _isPromoError = false;
  bool _isValidatingPromo = false;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isDisposed = false;
  String? _errorMessage;
  String? _lastAuthUserId;

  CartController({
    required CartRepository cartRepository,
    required PromotionRepository promotionRepository,
    required AuthController authController,
    WishlistController? wishlistController,
    bool autoLoadOnAuth = true,
  }) : _cartRepository = cartRepository,
       _promotionRepository = promotionRepository,
       _authController = authController,
       _wishlistController = wishlistController,
       _autoLoadOnAuth = autoLoadOnAuth {
    _lastAuthUserId = _authController.sessionUser?.id;
    _authController.addListener(_onAuthChanged);
  }

  CartModel get cart => _cart;
  List<CartItem> get items => List.unmodifiable(_cart.items);
  int get totalLineItems => _cart.totalLineItems;
  int get totalQuantity => _authController.isLoggedIn ? _cart.totalQuantity : 0;
  int get selectedLineItemCount => _cart.selectedLineItemCount;
  int get selectedQuantity => _cart.selectedQuantity;
  bool get isAllSelected => _cart.isAllSelected;
  double get estimatedSubtotal => _cart.estimatedSubtotal;
  double get estimatedShippingFee => _cart.estimatedShippingFee;
  double get freeShippingThreshold => _cart.freeShippingThreshold;

  double get discountAmount {
    final promo = _appliedPromo;
    if (promo == null || !promo.valid || _cart.estimatedSubtotal <= 0) {
      return 0.0;
    }
    return promo.discountAmount.clamp(0.0, _cart.estimatedSubtotal).toDouble();
  }

  double get estimatedTotal {
    final total =
        _cart.estimatedSubtotal + _cart.estimatedShippingFee - discountAmount;
    return total > 0 ? total : 0.0;
  }

  PromotionValidation? get appliedPromo => _appliedPromo;
  String? get promoFeedbackMessage => _promoFeedbackMessage;
  bool get isPromoError => _isPromoError;

  /// The code stopped working because the bag changed.
  bool get wasPromoDropped =>
      _isPromoRecheck && _isPromoError && _pausedPromoCode == null;
  bool get isValidatingPromo => _isValidatingPromo;
  bool get isLoading => _isLoading;
  bool get isMutating => _pendingChanges.isNotEmpty;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void _onAuthChanged() {
    if (_isDisposed) return;
    if (!_authController.isLoggedIn) {
      final hadState =
          _cart.items.isNotEmpty ||
          _hasLoaded ||
          _appliedPromo != null ||
          _errorMessage != null;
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
        unawaited(loadCart(refresh: true));
      }
    }
  }

  bool _isSessionValid(String? requestUserId) =>
      !_isDisposed &&
      _authController.isLoggedIn &&
      _authController.sessionUser?.id == requestUserId;

  void _resetState() {
    _cart = const CartModel.empty();
    _confirmedCart = null;
    _pendingChanges.clear();
    _wantedQuantities.clear();
    // The next user must not wait for this user's requests.
    _lastRequest = null;
    _appliedPromo = null;
    _pausedPromoCode = null;
    _promoFeedbackMessage = null;
    _isPromoError = false;
    _isValidatingPromo = false;
    _isLoading = false;
    _hasLoaded = false;
    _errorMessage = null;
  }

  void _applyServerCart(CartModel nextCart) {
    _cart = nextCart;
    _hasLoaded = true;
    _errorMessage = null;
    final promo = _appliedPromo;
    final code = promo?.code ?? _pausedPromoCode;
    if (nextCart.isEmpty) {
      _appliedPromo = null;
      _pausedPromoCode = null;
      _promoFeedbackMessage = null;
      _isPromoError = false;
    } else if (code != null &&
        (promo == null ||
            (nextCart.estimatedSubtotal - promo.evaluatedSubtotal).abs() >
                0.009)) {
      // The discount depends on the subtotal, so ask again.
      _appliedPromo = null;
      unawaited(validatePromo(code, isRecheck: true));
    }
  }

  /// Sends requests one at a time, so their answers cannot arrive out of order.
  Future<T> _inTurn<T>(Future<T> Function() request) {
    final previous = _lastRequest;
    final current = previous == null
        ? request()
        : previous.then((_) => request());
    late final Future<void> done;
    done = current.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_lastRequest, done)) _lastRequest = null;
    });
    _lastRequest = done;
    return current;
  }

  /// Shows [optimistic] at once, then sends the change when it is its turn.
  /// The server's cart is only shown once no newer change is waiting.
  Future<bool> _change(
    Future<CartModel?> Function() send, {
    CartModel? optimistic,
  }) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    final change = Object();
    _pendingChanges.add(change);
    if (optimistic != null) _cart = optimistic;
    _errorMessage = null;
    _safeNotify();

    String? error;
    try {
      final serverCart = await _inTurn(
        () async => _isSessionValid(requestUserId) ? await send() : null,
      );
      if (!_isSessionValid(requestUserId)) return false;
      if (serverCart != null) _confirmedCart = serverCart;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      error = _formatError(e);
    }

    _pendingChanges.remove(change);
    final confirmed = _confirmedCart;
    if (_pendingChanges.isEmpty) {
      _wantedQuantities.clear();
      if (confirmed != null) _applyServerCart(confirmed);
    }
    _errorMessage = error;
    _safeNotify();
    return error == null;
  }

  Future<void> ensureLoaded() async {
    if (!_authController.isLoggedIn || _hasLoaded || _isLoading) return;
    await loadCart(refresh: true);
  }

  Future<void> loadCart({bool refresh = false}) async {
    if (!_authController.isLoggedIn) {
      _resetState();
      _safeNotify();
      return;
    }
    if (_isLoading) return;

    final requestUserId = _authController.sessionUser?.id;
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final loaded = await _inTurn(
        () async => _isSessionValid(requestUserId)
            ? await _cartRepository.getCurrentCart()
            : null,
      );
      if (loaded == null || !_isSessionValid(requestUserId)) return;
      _confirmedCart = loaded;
      if (_pendingChanges.isEmpty) _applyServerCart(loaded);
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return;
      _errorMessage = _formatError(e);
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<bool> addItem({required String variantId, int quantity = 1}) =>
      _change(
        () => _cartRepository.addItem(variantId: variantId, quantity: quantity),
      );

  Future<bool> updateItemQuantity(String cartItemId, int quantity) async {
    final index = _cart.items.indexWhere((i) => i.id == cartItemId);
    if (index == -1) return false;

    final requestUserId = _authController.sessionUser?.id;
    final existing = _cart.items[index];
    final maxAllowed = existing.availableStock > 0
        ? existing.availableStock.clamp(1, 99)
        : 1;
    final cappedQuantity = quantity.clamp(1, maxAllowed);
    _wantedQuantities[cartItemId] = cappedQuantity;

    return _change(
      () async {
        // Skipped when the shopper has tapped on to another quantity.
        if (_wantedQuantities[cartItemId] != cappedQuantity) return null;
        try {
          return await _cartRepository.updateItem(
            cartItemId,
            quantity: cappedQuantity,
          );
        } on ApiException catch (e) {
          if (e.isValidationError || e.isConflict) {
            // Rejected because the stock we show is old, so fetch it again.
            try {
              final fresh = await _cartRepository.getCurrentCart();
              if (_isSessionValid(requestUserId)) _confirmedCart = fresh;
            } catch (_) {}
          }
          rethrow;
        }
      },
      optimistic: _withItem(index, existing.copyWith(quantity: cappedQuantity)),
    );
  }

  Future<bool> toggleItemSelection(String cartItemId, bool selected) async {
    final index = _cart.items.indexWhere((i) => i.id == cartItemId);
    if (index == -1) return false;
    return _change(
      () => _cartRepository.updateItem(cartItemId, selected: selected),
      optimistic: _withItem(
        index,
        _cart.items[index].copyWith(isSelected: selected),
      ),
    );
  }

  CartModel _withItem(int index, CartItem item) =>
      _cart.copyWith(items: List<CartItem>.from(_cart.items)..[index] = item);

  CartModel _withoutItem(String cartItemId) => _cart.copyWith(
    items: _cart.items.where((i) => i.id != cartItemId).toList(),
  );

  Future<bool> selectAll(bool selected) => _change(
    () => _cartRepository.selectAll(selected),
    optimistic: _cart.copyWith(
      items: _cart.items
          .map((item) => item.copyWith(isSelected: selected))
          .toList(),
    ),
  );

  Future<bool> removeItem(String cartItemId) => _change(
    () => _cartRepository.removeItem(cartItemId),
    optimistic: _withoutItem(cartItemId),
  );

  Future<bool> moveItemToWishlist(String cartItemId) async {
    final ok = await _change(
      () => _cartRepository.moveItemToWishlist(cartItemId),
      optimistic: _withoutItem(cartItemId),
    );
    if (ok) unawaited(_wishlistController?.loadWishlist(refresh: true));
    return ok;
  }

  Future<bool> clearCart() => _change(() async {
    await _cartRepository.clearCart();
    return const CartModel.empty();
  });

  Future<PromotionValidation?> validatePromo(
    String rawCode, {
    bool isRecheck = false,
  }) async {
    if (!_authController.isLoggedIn) return null;
    _isPromoRecheck = isRecheck;
    _pausedPromoCode = null;
    final cleanCode = rawCode.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      _appliedPromo = null;
      _promoFeedbackMessage = 'Please enter a promotion code.';
      _isPromoError = true;
      _safeNotify();
      return null;
    }
    if (_cart.estimatedSubtotal <= 0) {
      _appliedPromo = null;
      _pausedPromoCode = cleanCode;
      _promoFeedbackMessage =
          'Select at least one available item to apply a promo code.';
      _isPromoError = true;
      _safeNotify();
      return null;
    }

    final requestUserId = _authController.sessionUser?.id;
    final evaluatedSubtotal = _cart.estimatedSubtotal;
    _isValidatingPromo = true;
    _promoFeedbackMessage = null;
    _isPromoError = false;
    _safeNotify();

    try {
      final result = await _promotionRepository.validatePromotion(
        code: cleanCode,
        subtotal: evaluatedSubtotal,
      );
      if (!_isSessionValid(requestUserId)) return null;
      if ((_cart.estimatedSubtotal - evaluatedSubtotal).abs() > 0.009) {
        // The bag changed in the meantime.
        if (_cart.isEmpty) return null;
        return await validatePromo(cleanCode, isRecheck: isRecheck);
      }
      if (result.valid) {
        _appliedPromo = result;
        _promoFeedbackMessage = result.message.isNotEmpty
            ? result.message
            : 'Promo code "$cleanCode" applied.';
        _isPromoError = false;
      } else {
        _appliedPromo = null;
        _promoFeedbackMessage = result.message.isNotEmpty
            ? result.message
            : 'Promo code "$cleanCode" is not valid.';
        _isPromoError = true;
      }
      return result;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return null;
      _appliedPromo = null;
      _promoFeedbackMessage = _formatError(e);
      _isPromoError = true;
      return null;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isValidatingPromo = false;
        _safeNotify();
      }
    }
  }

  void clearPromo() {
    _appliedPromo = null;
    _pausedPromoCode = null;
    _promoFeedbackMessage = null;
    _isPromoError = false;
    _safeNotify();
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authController.removeListener(_onAuthChanged);
    super.dispose();
  }
}
