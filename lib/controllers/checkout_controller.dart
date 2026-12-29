import 'dart:async';

import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../core/network/idempotency.dart';
import '../models/checkout_models.dart';
import '../models/payment_method.dart';
import '../repositories/checkout_repository.dart';
import 'cart_controller.dart';

class CheckoutController extends ChangeNotifier {
  final CheckoutRepository _checkoutRepository;
  final IdempotencyKeyGenerator _idempotency;
  final CartController? _cartController;
  final List<PaymentMethodOption> _initialPaymentMethods;

  PaymentMethod? _chosenPaymentMethod;
  CheckoutPreview? _preview;
  CheckoutOrder? _placedOrder;
  bool _isLoadingPreview = false;
  bool _isPlacingOrder = false;
  String? _previewError;
  String? _placeOrderError;
  int? _lastErrorStatusCode;

  String? _activeIdempotencyKey;
  String? _activeInputSignature;
  int _previewGeneration = 0;
  bool _isDisposed = false;

  CheckoutController({
    required CheckoutRepository checkoutRepository,
    IdempotencyKeyGenerator idempotency = const IdempotencyKeyGenerator(),
    CartController? cartController,
    List<PaymentMethodOption> initialPaymentMethods = const [],
  }) : _checkoutRepository = checkoutRepository,
       _idempotency = idempotency,
       _cartController = cartController,
       _initialPaymentMethods = initialPaymentMethods;

  CheckoutPreview? get preview => _preview;
  CheckoutOrder? get placedOrder => _placedOrder;
  bool get isLoadingPreview => _isLoadingPreview;
  bool get isPlacingOrder => _isPlacingOrder;
  String? get previewError => _previewError;
  String? get placeOrderError => _placeOrderError;
  int? get lastErrorStatusCode => _lastErrorStatusCode;
  bool get isConflictError => _lastErrorStatusCode == 409;
  String? get currentIdempotencyKey => _activeIdempotencyKey;

  /// Empty when the backend does not send payment methods yet.
  List<PaymentMethodOption> get paymentMethods =>
      _preview?.availablePaymentMethods ?? _initialPaymentMethods;

  /// Null when the shopper has to choose before ordering.
  PaymentMethod? get selectedPaymentMethod =>
      resolvePaymentMethod(paymentMethods, _chosenPaymentMethod);

  void selectPaymentMethod(PaymentMethod method) {
    if (_isPlacingOrder || _isDisposed) return;
    _chosenPaymentMethod = method;
    _placeOrderError = null;
    _lastErrorStatusCode = null;
    _safeNotify();
  }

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
    final method = selectedPaymentMethod?.apiValue ?? '';
    return '$normalizedAddr|$normalizedPromo|$normalizedNotes|$normalizedCart|$method';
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
    if (_isDisposed) return null;
    final generation = ++_previewGeneration;
    _isLoadingPreview = true;
    _previewError = null;
    _placeOrderError = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      final nextPreview = await _checkoutRepository.previewCheckout(
        shippingAddressId: shippingAddressId,
        promoCode: promoCode,
        notes: notes,
      );
      if (_isDisposed || generation != _previewGeneration) return null;
      // The shopper has seen this method, so a new preview may not swap it.
      if (paymentMethods.isNotEmpty) {
        _chosenPaymentMethod ??= selectedPaymentMethod;
      }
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
      if (_isDisposed || generation != _previewGeneration) return null;
      _captureError(e, isPreview: true);
      return null;
    } finally {
      if (!_isDisposed && generation == _previewGeneration) {
        _isLoadingPreview = false;
        _safeNotify();
      }
    }
  }

  Future<CheckoutOrder?> placeOrder({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
    String? cartSignature,
  }) async {
    if (_isPlacingOrder || _isDisposed) return null;
    final paymentMethod = selectedPaymentMethod;
    if (paymentMethod == null) return null;
    // Once tried, a default counts as the shopper's choice, so losing it asks
    // them to choose again instead of switching how they pay.
    _chosenPaymentMethod = paymentMethod;

    final idempotencyKey = resolveIdempotencyKey(
      shippingAddressId: shippingAddressId,
      promoCode: promoCode,
      notes: notes,
      cartSignature: cartSignature,
    );

    _isPlacingOrder = true;
    _placeOrderError = null;
    _lastErrorStatusCode = null;
    _safeNotify();

    try {
      final order = await _checkoutRepository.placeOrder(
        shippingAddressId: shippingAddressId,
        idempotencyKey: idempotencyKey,
        promoCode: promoCode,
        notes: notes,
        paymentMethod: paymentMethods.isEmpty ? null : paymentMethod.apiValue,
      );
      // The bag outlives this screen, so it is refreshed even after disposal.
      // Not awaited, because the time to pay is already running.
      _cartController?.clearPromo();
      unawaited(_cartController?.loadCart(refresh: true));
      if (_isDisposed) return order;
      _placedOrder = order;
      resetIdempotencyKey();
      return order;
    } catch (e) {
      if (_isDisposed) return null;
      // Preserve _activeIdempotencyKey & _activeInputSignature for safe retry.
      _captureError(e, isPreview: false);
      return null;
    } finally {
      if (!_isDisposed) {
        _isPlacingOrder = false;
        _safeNotify();
      }
    }
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _captureError(Object error, {required bool isPreview}) {
    final String message;
    if (error is ApiException) {
      message = error.displayMessage;
      _lastErrorStatusCode = error.statusCode;
      if (error.isValidationError || error.isConflict) {
        // Stock may have changed; let the bag show it.
        unawaited(_cartController?.loadCart(refresh: true));
      }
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
