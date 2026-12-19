import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../core/network/idempotency.dart';
import '../models/checkout_models.dart';
import '../repositories/checkout_repository.dart';
import 'cart_controller.dart';

class CheckoutController extends ChangeNotifier {
  final CheckoutRepository _checkoutRepository;
  final IdempotencyKeyGenerator _idempotency;
  final CartController? _cartController;

  CheckoutPreview? _preview;
  CheckoutOrder? _placedOrder;
  bool _isLoadingPreview = false;
  bool _isPlacingOrder = false;
  String? _previewError;
  String? _placeOrderError;
  int? _lastErrorStatusCode;

  String? _activeIdempotencyKey;
  String? _activeInputSignature;

  CheckoutController({
    required CheckoutRepository checkoutRepository,
    IdempotencyKeyGenerator idempotency = const IdempotencyKeyGenerator(),
    CartController? cartController,
  }) : _checkoutRepository = checkoutRepository,
       _idempotency = idempotency,
       _cartController = cartController;

  CheckoutPreview? get preview => _preview;
  CheckoutOrder? get placedOrder => _placedOrder;
  bool get isLoadingPreview => _isLoadingPreview;
  bool get isPlacingOrder => _isPlacingOrder;
  String? get previewError => _previewError;
  String? get placeOrderError => _placeOrderError;
  int? get lastErrorStatusCode => _lastErrorStatusCode;
  bool get isConflictError => _lastErrorStatusCode == 409;
  String? get currentIdempotencyKey => _activeIdempotencyKey;

  String buildInputSignature({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
    String? cartSignature,
  }) {
    final normalizedAddr = shippingAddressId.trim();
    final normalizedPromo = (promoCode ?? '').trim().toUpperCase();
    final normalizedNotes = (notes ?? '').trim();
    final normalizedCart = cartSignature ?? _currentCartSignature();
    return '$normalizedAddr|$normalizedPromo|$normalizedNotes|$normalizedCart';
  }

  String resolveIdempotencyKey({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
    String? cartSignature,
  }) {
    final signature = buildInputSignature(
      shippingAddressId: shippingAddressId,
      promoCode: promoCode,
      notes: notes,
      cartSignature: cartSignature,
    );
    if (_activeIdempotencyKey != null && _activeInputSignature == signature) {
      return _activeIdempotencyKey!;
    }
    _activeIdempotencyKey = _idempotency.nextKey();
    _activeInputSignature = signature;
    return _activeIdempotencyKey!;
  }

  void resetIdempotencyKey() {
    _activeIdempotencyKey = null;
    _activeInputSignature = null;
  }

  String _currentCartSignature() {
    final selected = _cartController?.cart.selectedItems;
    if (selected != null && selected.isNotEmpty) {
      final entries =
          selected
              .map((i) => '${i.id}:${i.variantId ?? ''}:${i.quantity}')
              .toList()
            ..sort();
      return entries.join(',');
    }
    final previewItems = _preview?.items;
    if (previewItems != null && previewItems.isNotEmpty) {
      final entries =
          previewItems.map((i) => '${i.variantId}:${i.quantity}').toList()
            ..sort();
      return entries.join(',');
    }
    return '';
  }

  Future<CheckoutPreview?> loadPreview({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  }) async {
    _isLoadingPreview = true;
    _previewError = null;
    _lastErrorStatusCode = null;
    notifyListeners();

    try {
      final nextPreview = await _checkoutRepository.previewCheckout(
        shippingAddressId: shippingAddressId,
        promoCode: promoCode,
        notes: notes,
      );
      _preview = nextPreview;
      final previewSig = buildInputSignature(
        shippingAddressId: shippingAddressId,
        promoCode: promoCode,
        notes: notes,
      );
      if (_activeInputSignature != null &&
          _activeInputSignature != previewSig) {
        resetIdempotencyKey();
      }
      return nextPreview;
    } catch (e) {
      _captureError(e, isPreview: true);
      return null;
    } finally {
      _isLoadingPreview = false;
      notifyListeners();
    }
  }

  Future<CheckoutOrder?> placeOrder({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
    String? cartSignature,
  }) async {
    if (_isPlacingOrder) return null;

    final idempotencyKey = resolveIdempotencyKey(
      shippingAddressId: shippingAddressId,
      promoCode: promoCode,
      notes: notes,
      cartSignature: cartSignature,
    );

    _isPlacingOrder = true;
    _placeOrderError = null;
    _lastErrorStatusCode = null;
    notifyListeners();

    try {
      final order = await _checkoutRepository.placeOrder(
        shippingAddressId: shippingAddressId,
        idempotencyKey: idempotencyKey,
        promoCode: promoCode,
        notes: notes,
      );
      _placedOrder = order;
      resetIdempotencyKey();

      final cart = _cartController;
      if (cart != null) {
        cart.clearPromo();
        try {
          await cart.loadCart(refresh: true);
        } catch (_) {}
      }
      return order;
    } catch (e) {
      // Preserve _activeIdempotencyKey & _activeInputSignature for safe retry.
      _captureError(e, isPreview: false);
      return null;
    } finally {
      _isPlacingOrder = false;
      notifyListeners();
    }
  }

  void _captureError(Object error, {required bool isPreview}) {
    final String message;
    if (error is ApiException) {
      message = error.displayMessage;
      _lastErrorStatusCode = error.statusCode;
    } else {
      message = error.toString();
      _lastErrorStatusCode = null;
    }
    if (isPreview) {
      _previewError = message;
    } else {
      _placeOrderError = message;
    }
  }
}
