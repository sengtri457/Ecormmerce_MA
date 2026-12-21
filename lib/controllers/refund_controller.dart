import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../core/network/idempotency.dart';
import '../models/refund_models.dart';
import '../repositories/refund_repository.dart';

class RefundController extends ChangeNotifier {
  final RefundRepository _refundRepository;
  final IdempotencyKeyGenerator _idempotency;

  RefundModel? _currentRefund;
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _loadError;
  String? _submitError;
  int? _lastErrorStatusCode;

  String? _activeIdempotencyKey;
  String? _activeInputSignature;

  RefundController({
    required RefundRepository refundRepository,
    IdempotencyKeyGenerator idempotency = const IdempotencyKeyGenerator(),
  }) : _refundRepository = refundRepository,
       _idempotency = idempotency;

  RefundModel? get currentRefund => _currentRefund;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get loadError => _loadError;
  String? get submitError => _submitError;
  int? get lastErrorStatusCode => _lastErrorStatusCode;
  bool get isConflictError => _lastErrorStatusCode == 409;
  String? get currentIdempotencyKey => _activeIdempotencyKey;

  void seedRefund(RefundModel? refund) {
    _currentRefund ??= refund;
  }

  String buildInputSignature({
    required String orderId,
    required String reason,
    String? customerRefundAccount,
  }) {
    return '$orderId|${reason.trim()}|${(customerRefundAccount ?? '').trim()}';
  }

  String resolveIdempotencyKey({
    required String orderId,
    required String reason,
    String? customerRefundAccount,
  }) {
    final signature = buildInputSignature(
      orderId: orderId,
      reason: reason,
      customerRefundAccount: customerRefundAccount,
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

  Future<RefundModel?> loadOrderRefund(String orderId) async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();

    try {
      final refund = await _refundRepository.getOrderRefund(orderId);
      _currentRefund = refund;
      return refund;
    } catch (e) {
      _loadError = _formatError(e);
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<RefundModel?> submitRefundRequest({
    required String orderId,
    required String reason,
    String? customerRefundAccount,
  }) async {
    if (_isSubmitting) return null;

    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      _submitError = 'Please enter a reason for your refund request.';
      _lastErrorStatusCode = null;
      notifyListeners();
      return null;
    }

    final idempotencyKey = resolveIdempotencyKey(
      orderId: orderId,
      reason: trimmedReason,
      customerRefundAccount: customerRefundAccount,
    );

    _isSubmitting = true;
    _submitError = null;
    _lastErrorStatusCode = null;
    notifyListeners();

    try {
      final refund = await _refundRepository.submitRefundRequest(
        orderId: orderId,
        reason: trimmedReason,
        idempotencyKey: idempotencyKey,
        customerRefundAccount: customerRefundAccount,
      );
      _currentRefund = refund;
      resetIdempotencyKey();
      return refund;
    } on ApiException catch (e) {
      _submitError = e.displayMessage;
      _lastErrorStatusCode = e.statusCode;
      if (e.isConflict) {
        resetIdempotencyKey();
        try {
          final existing = await _refundRepository.getOrderRefund(orderId);
          if (existing != null) {
            _currentRefund = existing;
          }
        } catch (_) {
          // Keep the conflict error surfaced even if reload fails.
        }
      }
      return null;
    } catch (e) {
      // Preserve active idempotency key for safe retries on network/unknown failures.
      _submitError = e.toString();
      _lastErrorStatusCode = null;
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString();
  }
}
