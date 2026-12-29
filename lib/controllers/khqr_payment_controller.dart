import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/payment_models.dart';
import '../repositories/payment_repository.dart';
import '../services/khqr_payload_service.dart';

class KhqrPaymentController extends ChangeNotifier {
  static const Duration minimumVerifyInterval = Duration(milliseconds: 3500);
  static const Duration defaultPollInterval = Duration(milliseconds: 3500);
  static const Duration defaultVerifyCooldown = Duration(milliseconds: 3500);
  static const Duration rateLimitBackoff = Duration(milliseconds: 5000);
  static const String notReceivedMessage = 'No payment received yet.';

  final PaymentRepository _paymentRepository;
  final KhqrPayloadService _khqrPayloadService;
  final Duration _pollInterval;
  final Duration _verifyCooldown;
  final DateTime Function() _clock;

  String? _orderId;
  KhqrPayment? _payment;
  ParsedKhqrPayload? _parsedQr;
  Timer? _pollTimer;
  Timer? _countdownTimer;
  DateTime? _cooldownUntil;

  bool _isInitiating = false;
  bool _isVerifying = false;
  bool _isCheckingManually = false;
  bool _isExpiredLocally = false;
  bool _isDisposed = false;
  String? _errorMessage;
  String? _infoMessage;

  KhqrPaymentController({
    required PaymentRepository paymentRepository,
    KhqrPayloadService khqrPayloadService = const KhqrPayloadService(),
    Duration pollInterval = defaultPollInterval,
    Duration verifyCooldown = defaultVerifyCooldown,
    DateTime Function()? clock,
  }) : _paymentRepository = paymentRepository,
       _khqrPayloadService = khqrPayloadService,
       _pollInterval = pollInterval < minimumVerifyInterval
           ? minimumVerifyInterval
           : pollInterval,
       _verifyCooldown = verifyCooldown < minimumVerifyInterval
           ? minimumVerifyInterval
           : verifyCooldown,
       _clock = clock ?? DateTime.now;

  KhqrPayment? get payment => _payment;
  ParsedKhqrPayload? get parsedQr => _parsedQr;
  bool get hasValidQr => _parsedQr?.isValid ?? false;
  String? get qrValidationError => (_parsedQr != null && !_parsedQr!.isValid)
      ? _parsedQr!.validationError
      : null;
  bool get isInitiating => _isInitiating;

  /// True from the shopper's tap until its answer. Background checks are silent.
  bool get isCheckingManually => _isCheckingManually;
  bool get isPolling => _pollTimer?.isActive ?? false;
  bool get isDisposed => _isDisposed;
  bool get isPaid => _payment?.isPaid ?? false;
  bool get isExpired =>
      !isPaid && (_isExpiredLocally || (_payment?.isExpired ?? false));
  bool get isCancelled => _payment?.isCancelled ?? false;
  bool get isFailed => _payment?.isFailed ?? false;
  bool get isTerminal =>
      isPaid ||
      isExpired ||
      isCancelled ||
      isFailed ||
      (_payment?.isRefunded ?? false);

  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;

  /// The countdown is over. The payment only counts as expired once a check
  /// made after this moment has not found it.
  bool get isTimeUp {
    final expiresAt = _payment?.expiresAt;
    return expiresAt != null && !expiresAt.isAfter(_clock());
  }

  Duration get remainingTime {
    final expiresAt = _payment?.expiresAt;
    if (expiresAt == null || _isExpiredLocally) return Duration.zero;
    final diff = expiresAt.difference(_clock());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get formattedCountdown {
    final remaining = remainingTime;
    final minutes = remaining.inMinutes.toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  bool get isInVerifyCooldown {
    final until = _cooldownUntil;
    return until != null && _clock().isBefore(until);
  }

  /// An expired payment can still be checked: it may have been paid in time.
  bool get _canCheck =>
      !_isDisposed &&
      !_isInitiating &&
      _payment != null &&
      (isExpired || (!isTerminal && hasValidQr));

  bool get canVerifyManually => _canCheck && !_isCheckingManually;

  void _inspectPaymentPayload(KhqrPayment payment) {
    if (payment.isTerminal && payment.qrPayload.trim().isEmpty) {
      _parsedQr = null;
      return;
    }
    _parsedQr = _khqrPayloadService.inspect(
      payment.qrPayload,
      expectedAmount: payment.amount,
      expectedCurrency: payment.currency,
    );
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  Future<KhqrPayment?> initiate({required String orderId}) async {
    if (_isDisposed || _isInitiating) return null;
    _orderId = orderId;
    _stopTimers();
    _isInitiating = true;
    _isExpiredLocally = false;
    _isCheckingManually = false;
    _parsedQr = null;
    _errorMessage = null;
    _infoMessage = null;
    _cooldownUntil = null;
    _safeNotify();

    try {
      // Omit currency so backend always uses the order's authoritative currency.
      final res = await _paymentRepository.initiateKhqr(orderId: orderId);
      if (_isDisposed) return null;
      _payment = res;
      _inspectPaymentPayload(res);

      if (isTimeUp) {
        _isExpiredLocally = true;
        _stopTimers();
      } else if (isTerminal || !hasValidQr) {
        _stopTimers();
      } else {
        _startCountdownTimer();
        _scheduleCheck(_pollInterval);
      }
      return res;
    } catch (e) {
      if (_isDisposed) return null;
      _errorMessage = _formatError(e);
      return null;
    } finally {
      _isInitiating = false;
      _safeNotify();
    }
  }

  Future<KhqrPayment?> verifyNow({bool isManual = true}) async {
    if (!_canCheck) return _payment;
    if (isManual) _isCheckingManually = true;

    if (_isVerifying || isInVerifyCooldown) {
      // The backend refuses checks under 3 s apart, so the running check or
      // the next allowed one answers this.
      if (!_isVerifying) _scheduleCheck(_cooldownUntil!.difference(_clock()));
      _safeNotify();
      return _payment;
    }
    return _check();
  }

  Future<KhqrPayment?> _check() async {
    _pollTimer?.cancel();
    _pollTimer = null;

    final isLastCheck = isTimeUp;
    _isVerifying = true;
    _cooldownUntil = _clock().add(_verifyCooldown);
    _safeNotify();

    try {
      final res = await _paymentRepository.verifyPayment(_orderId!);
      if (_isDisposed) return null;
      _payment = res;
      if (res.qrPayload != _parsedQr?.rawPayload) {
        _inspectPaymentPayload(res);
      }
      _errorMessage = null;
      if (_isCheckingManually) {
        _infoMessage = notReceivedMessage;
      } else if (_infoMessage != notReceivedMessage) {
        _infoMessage = null;
      }
      _isCheckingManually = false;
      _isExpiredLocally = isLastCheck && isTimeUp;
      if (isTerminal || !hasValidQr) {
        _stopTimers();
      } else {
        _startCountdownTimer();
        _scheduleCheck(_pollInterval);
      }
      return res;
    } catch (e) {
      if (_isDisposed) return null;
      if (e is ApiException && e.isRateLimited) {
        // Not an answer yet, so a waiting tap keeps waiting.
        _infoMessage ??= 'Checking payment status shortly...';
        _cooldownUntil = _clock().add(rateLimitBackoff);
        _scheduleCheck(rateLimitBackoff);
      } else {
        _errorMessage = _formatError(e);
        _infoMessage = null;
        _isCheckingManually = false;
        if (isLastCheck) {
          _isExpiredLocally = true;
          _stopTimers();
        } else {
          _scheduleCheck(_pollInterval);
        }
      }
      return _payment;
    } finally {
      _isVerifying = false;
      _safeNotify();
    }
  }

  void _startCountdownTimer() {
    if (_countdownTimer != null || isTimeUp || _payment?.expiresAt == null) {
      return;
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      // The next check is then the last one.
      if (isTimeUp) {
        timer.cancel();
        _countdownTimer = null;
      }
      _safeNotify();
    });
  }

  void _scheduleCheck(Duration delay) {
    _pollTimer?.cancel();
    _pollTimer = Timer(delay, () {
      if (_canCheck && !_isVerifying) unawaited(_check());
    });
  }

  void stopPolling() => _stopTimers();

  void _stopTimers() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopTimers();
    super.dispose();
  }
}
