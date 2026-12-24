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
  static const _promoDroppedMessage =
      'Cart changed — please re-apply promo code';

  final CartRepository _cartRepository;
  final PromotionRepository _promotionRepository;
  final AuthController _authController;
  final WishlistController? _wishlistController;
  final bool _autoLoadOnAuth;

  CartModel _cart = const CartModel.empty();
  PromotionValidation? _appliedPromo;
  String? _promoFeedbackMessage;
  bool _isPromoError = false;
  bool _isValidatingPromo = false;
  bool _isLoading = false;
  bool _isMutating = false;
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
  bool get wasPromoDropped => _promoFeedbackMessage == _promoDroppedMessage;
  bool get isValidatingPromo => _isValidatingPromo;
  bool get isLoading => _isLoading;
  bool get isMutating => _isMutating;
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
    _appliedPromo = null;
    _promoFeedbackMessage = null;
    _isPromoError = false;
    _isValidatingPromo = false;
    _isLoading = false;
    _isMutating = false;
    _hasLoaded = false;
    _errorMessage = null;
  }

  void _applyServerCart(CartModel nextCart) {
    _cart = nextCart;
    _hasLoaded = true;
    _errorMessage = null;
    final promo = _appliedPromo;
    if (nextCart.isEmpty) {
      _appliedPromo = null;
      _promoFeedbackMessage = null;
      _isPromoError = false;
    } else if (promo != null &&
        (nextCart.estimatedSubtotal <= 0 ||
            (nextCart.estimatedSubtotal - promo.evaluatedSubtotal).abs() >
                0.009)) {
      _appliedPromo = null;
      _promoFeedbackMessage = _promoDroppedMessage;
      _isPromoError = true;
    }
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
      final loaded = await _cartRepository.getCurrentCart();
      if (!_isSessionValid(requestUserId)) return;
      _applyServerCart(loaded);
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

  Future<bool> addItem({required String variantId, int quantity = 1}) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final updated = await _cartRepository.addItem(
        variantId: variantId,
        quantity: quantity,
      );
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(updated);
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> updateItemQuantity(String cartItemId, int quantity) async {
    if (!_authController.isLoggedIn) return false;
    final index = _cart.items.indexWhere((i) => i.id == cartItemId);
    if (index == -1) return false;

    final requestUserId = _authController.sessionUser?.id;
    final existing = _cart.items[index];
    final maxAllowed = existing.availableStock > 0
        ? existing.availableStock.clamp(1, 99)
        : 1;
    final cappedQuantity = quantity.clamp(1, maxAllowed);

    final prevCart = _cart;
    final prevPromo = _appliedPromo;
    final prevPromoMsg = _promoFeedbackMessage;
    final prevPromoErr = _isPromoError;

    final updatedItems = List<CartItem>.from(_cart.items);
    updatedItems[index] = existing.copyWith(quantity: cappedQuantity);
    _cart = _cart.copyWith(items: updatedItems);
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final serverCart = await _cartRepository.updateItem(
        cartItemId,
        quantity: cappedQuantity,
      );
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(serverCart);
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _cart = prevCart;
      _appliedPromo = prevPromo;
      _promoFeedbackMessage = prevPromoMsg;
      _isPromoError = prevPromoErr;
      if (e is ApiException && (e.isValidationError || e.isConflict)) {
        // Rejected because the stock we show is old, so fetch it again.
        try {
          final fresh = await _cartRepository.getCurrentCart();
          if (!_isSessionValid(requestUserId)) return false;
          _applyServerCart(fresh);
        } catch (_) {
          if (!_isSessionValid(requestUserId)) return false;
        }
      }
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> toggleItemSelection(String cartItemId, bool selected) async {
    if (!_authController.isLoggedIn) return false;
    final index = _cart.items.indexWhere((i) => i.id == cartItemId);
    if (index == -1) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prevCart = _cart;
    final prevPromo = _appliedPromo;
    final prevPromoMsg = _promoFeedbackMessage;
    final prevPromoErr = _isPromoError;

    final updatedItems = List<CartItem>.from(_cart.items);
    updatedItems[index] = updatedItems[index].copyWith(isSelected: selected);
    _cart = _cart.copyWith(items: updatedItems);
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final serverCart = await _cartRepository.updateItem(
        cartItemId,
        selected: selected,
      );
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(serverCart);
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _cart = prevCart;
      _appliedPromo = prevPromo;
      _promoFeedbackMessage = prevPromoMsg;
      _isPromoError = prevPromoErr;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> selectAll(bool selected) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prevCart = _cart;
    final prevPromo = _appliedPromo;
    final prevPromoMsg = _promoFeedbackMessage;
    final prevPromoErr = _isPromoError;

    _cart = _cart.copyWith(
      items: _cart.items
          .map((item) => item.copyWith(isSelected: selected))
          .toList(),
    );
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final serverCart = await _cartRepository.selectAll(selected);
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(serverCart);
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _cart = prevCart;
      _appliedPromo = prevPromo;
      _promoFeedbackMessage = prevPromoMsg;
      _isPromoError = prevPromoErr;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> removeItem(String cartItemId) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prevCart = _cart;
    final prevPromo = _appliedPromo;
    final prevPromoMsg = _promoFeedbackMessage;
    final prevPromoErr = _isPromoError;

    _cart = _cart.copyWith(
      items: _cart.items.where((i) => i.id != cartItemId).toList(),
    );
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final serverCart = await _cartRepository.removeItem(cartItemId);
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(serverCart);
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _cart = prevCart;
      _appliedPromo = prevPromo;
      _promoFeedbackMessage = prevPromoMsg;
      _isPromoError = prevPromoErr;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> moveItemToWishlist(String cartItemId) async {
    if (!_authController.isLoggedIn) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prevCart = _cart;
    final prevPromo = _appliedPromo;
    final prevPromoMsg = _promoFeedbackMessage;
    final prevPromoErr = _isPromoError;

    _cart = _cart.copyWith(
      items: _cart.items.where((i) => i.id != cartItemId).toList(),
    );
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final serverCart = await _cartRepository.moveItemToWishlist(cartItemId);
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(serverCart);
      if (_wishlistController != null) {
        unawaited(_wishlistController.loadWishlist(refresh: true));
      }
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _cart = prevCart;
      _appliedPromo = prevPromo;
      _promoFeedbackMessage = prevPromoMsg;
      _isPromoError = prevPromoErr;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<bool> clearCart() async {
    if (!_authController.isLoggedIn) return false;
    final requestUserId = _authController.sessionUser?.id;
    _isMutating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      await _cartRepository.clearCart();
      if (!_isSessionValid(requestUserId)) return false;
      _applyServerCart(const CartModel.empty());
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _errorMessage = _formatError(e);
      return false;
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isMutating = false;
        _safeNotify();
      }
    }
  }

  Future<PromotionValidation?> validatePromo(String rawCode) async {
    if (!_authController.isLoggedIn) return null;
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
        return null;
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
