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
  String? get qrValidationError =>
      (_parsedQr != null && !_parsedQr!.isValid)
          ? _parsedQr!.validationError
          : null;
  bool get isInitiating => _isInitiating;
  bool get isVerifying => _isVerifying;
  bool get isPolling => _pollTimer?.isActive ?? false;
  bool get isDisposed => _isDisposed;
  bool get isPaid => _payment?.isPaid ?? false;
  bool get isExpired => _isExpiredLocally || (_payment?.isExpired ?? false);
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

  int get cooldownSecondsRemaining {
    final until = _cooldownUntil;
    if (until == null) return 0;
    final diffMs = until.difference(_clock()).inMilliseconds;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  bool get canVerifyManually =>
      !_isInitiating &&
      !_isVerifying &&
      !isTerminal &&
      !isInVerifyCooldown &&
      _payment != null &&
      hasValidQr;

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

      final alreadyExpired =
          res.expiresAt != null && !res.expiresAt!.isAfter(_clock());
      if (alreadyExpired) {
        _isExpiredLocally = true;
        _stopTimers();
      } else if (isTerminal || !hasValidQr) {
        _stopTimers();
      } else {
        _startCountdownTimer();
        _scheduleNextPoll(_pollInterval);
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

  Future<KhqrPayment?> refreshStatus() async {
    final orderId = _orderId;
    if (_isDisposed || orderId == null) return null;
    try {
      final res = await _paymentRepository.getPaymentStatus(orderId);
      if (_isDisposed) return null;
      _payment = res;
      if (res.qrPayload != _parsedQr?.rawPayload) {
        _inspectPaymentPayload(res);
      }
      if (res.expiresAt != null) {
        _isExpiredLocally = !res.expiresAt!.isAfter(_clock());
      }
      if (isTerminal || !hasValidQr) {
        _stopTimers();
      }
      _errorMessage = null;
      _safeNotify();
      return res;
    } catch (e) {
      if (_isDisposed) return null;
      _errorMessage = _formatError(e);
      _safeNotify();
      return null;
    }
  }

  Future<KhqrPayment?> verifyNow({bool isManual = true}) async {
    final orderId = _orderId;
    if (_isDisposed || orderId == null || _isVerifying || isTerminal) {
      return _payment;
    }
    if (isManual && isInVerifyCooldown) {
      return _payment;
    }

    _pollTimer?.cancel();
    _pollTimer = null;

    _isVerifying = true;
    _cooldownUntil = _clock().add(_verifyCooldown);
    _errorMessage = null;
    _safeNotify();

    try {
      final res = await _paymentRepository.verifyPayment(orderId);
      if (_isDisposed) return null;
      _payment = res;
      if (res.qrPayload != _parsedQr?.rawPayload) {
        _inspectPaymentPayload(res);
      }
      _infoMessage = null;
      if (res.expiresAt != null) {
        _isExpiredLocally = !res.expiresAt!.isAfter(_clock());
      }
      if (isTerminal || !hasValidQr) {
        _stopTimers();
      } else {
        _scheduleNextPoll(_pollInterval);
      }
      return res;
    } catch (e) {
      if (_isDisposed) return null;
      if (e is ApiException && e.isRateLimited) {
        _infoMessage = 'Checking payment status shortly...';
        _cooldownUntil = _clock().add(rateLimitBackoff);
        if (!isTerminal) {
          _scheduleNextPoll(rateLimitBackoff);
        }
      } else {
        _errorMessage = _formatError(e);
        if (!isTerminal) {
          _scheduleNextPoll(_pollInterval);
        }
      }
      return _payment;
    } finally {
      _isVerifying = false;
      _safeNotify();
    }
  }

  void _startCountdownTimer() {
    _countdownTimer?.cancel();
    if (_payment?.expiresAt == null || isTerminal || _isDisposed) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isDisposed || isTerminal) {
        _stopTimers();
        return;
      }
      if (remainingTime <= Duration.zero) {
        _isExpiredLocally = true;
        _stopTimers();
        _safeNotify();
        return;
      }
      _safeNotify();
    });
  }

  void _scheduleNextPoll(Duration delay) {
    _pollTimer?.cancel();
    if (_isDisposed || isTerminal) return;
    _pollTimer = Timer(delay, () {
      if (!_isDisposed && !isTerminal) {
        unawaited(verifyNow(isManual: false));
      }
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
