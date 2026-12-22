import 'dart:async';
import 'package:ecormmerce_ma/controllers/khqr_payment_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/payment_models.dart';
import 'package:ecormmerce_ma/repositories/payment_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/khqr_fixtures.dart';

final String _validQr = buildValidKhqrPayload(amount: 108.0);

class _FakePaymentRepo implements PaymentRepository {
  String? lastInitiateCurrency;
  int initiateCalls = 0;
  int verifyCalls = 0;
  Completer<KhqrPayment>? nextInitiateCompleter;
  String qrPayload = _validQr;
  PaymentStatus statusOnRefresh = PaymentStatus.pending;
  String orderStatusOnRefresh = 'PENDING_PAYMENT';
  DateTime? expiresAtOnRefresh;
  final List<Object> verifyResponses = [];
  DateTime expiresAt;

  _FakePaymentRepo(this.expiresAt);

  KhqrPayment _buildPayment({
    PaymentStatus status = PaymentStatus.pending,
    String orderStatus = 'PENDING_PAYMENT',
    DateTime? overrideExpiresAt,
  }) => KhqrPayment(
    paymentId: 'pay-1',
    orderId: 'ord-1',
    orderNumber: 'MA-20261221-001',
    orderStatus: orderStatus,
    paymentStatus: status,
    amount: 108.0,
    currency: 'USD',
    qrPayload: qrPayload,
    expiresAt: overrideExpiresAt ?? expiresAt,
  );

  @override
  Future<KhqrPayment> initiateKhqr({
    required String orderId,
    String? currency,
  }) async {
    initiateCalls++;
    lastInitiateCurrency = currency;
    if (nextInitiateCompleter != null) {
      final c = nextInitiateCompleter!;
      nextInitiateCompleter = null;
      return c.future;
    }
    return _buildPayment();
  }

  @override
  Future<KhqrPayment> getPaymentStatus(String orderId) async => _buildPayment(
    status: statusOnRefresh,
    orderStatus: orderStatusOnRefresh,
    overrideExpiresAt: expiresAtOnRefresh,
  );

  @override
  Future<KhqrPayment> verifyPayment(String orderId) async {
    verifyCalls++;
    if (verifyResponses.isEmpty) {
      return _buildPayment();
    }
    final next = verifyResponses.removeAt(0);
    if (next is Exception) throw next;
    return next as KhqrPayment;
  }
}

void main() {
  testWidgets('polls at >=3500ms, recovers from 429 cooldown, and stops timers on PAID', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 12, 21, 8, 0, 0);
    final repo = _FakePaymentRepo(now.add(const Duration(minutes: 15)));
    repo.verifyResponses.addAll([
      const ApiException(
        statusCode: 429,
        errorCode: 'RATE_LIMIT_EXCEEDED',
        message: 'Too many requests',
      ),
      KhqrPayment(
        paymentId: 'pay-1',
        orderId: 'ord-1',
        orderNumber: 'MA-20261221-001',
        orderStatus: 'PAID',
        paymentStatus: PaymentStatus.paid,
        amount: 108.0,
        currency: 'USD',
        qrPayload: _validQr,
        expiresAt: now.add(const Duration(minutes: 15)),
      ),
    ]);

    final controller = KhqrPaymentController(
      paymentRepository: repo,
      clock: () => now,
    );

    await controller.initiate(orderId: 'ord-1');
    expect(repo.lastInitiateCurrency, isNull);
    expect(controller.isPolling, isTrue);

    // At 3000ms (< 3500ms), poll must NOT have fired yet
    now = now.add(const Duration(milliseconds: 3000));
    await tester.pump(const Duration(milliseconds: 3000));
    expect(repo.verifyCalls, 0);

    // At 3500ms, first poll fires and receives 429 -> backs off 5000ms
    now = now.add(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.verifyCalls, 1);
    expect(controller.errorMessage, isNull);
    expect(controller.infoMessage, 'Checking payment status shortly...');
    expect(controller.isInVerifyCooldown, isTrue);

    // At +4000ms during 5s backoff, must NOT fire yet
    now = now.add(const Duration(milliseconds: 4000));
    await tester.pump(const Duration(milliseconds: 4000));
    expect(repo.verifyCalls, 1);

    // At +1000ms (total 5s backoff), next poll fires -> PAID and stops all timers
    now = now.add(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(repo.verifyCalls, 2);
    expect(controller.isPaid, isTrue);
    expect(controller.isTerminal, isTrue);
    expect(controller.isPolling, isFalse);

    // Advancing further causes zero additional polls
    now = now.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 20));
    expect(repo.verifyCalls, 2);

    controller.dispose();
  });

  testWidgets('stops timers on expiry and dispose', (tester) async {
    var now = DateTime.utc(2026, 12, 21, 8, 0, 0);
    final repo = _FakePaymentRepo(now.add(const Duration(seconds: 3)));
    final controller = KhqrPaymentController(
      paymentRepository: repo,
      clock: () => now,
    );

    await controller.initiate(orderId: 'ord-1');
    expect(controller.formattedCountdown, '00:03');

    now = now.add(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    expect(controller.isExpired, isTrue);
    expect(controller.isTerminal, isTrue);
    expect(controller.isPolling, isFalse);
    expect(repo.verifyCalls, 0);

    await tester.pump(const Duration(seconds: 10));
    expect(repo.verifyCalls, 0);

    controller.dispose();
    expect(controller.isDisposed, isTrue);
  });

  test('rejects tampered/invalid KHQR payload without polling or manual verify', () async {
    final now = DateTime.utc(2026, 12, 21, 8, 0, 0);
    final repo = _FakePaymentRepo(now.add(const Duration(minutes: 15)))
      ..qrPayload = 'INVALID-KHQR-PAYLOAD';
    final controller = KhqrPaymentController(
      paymentRepository: repo,
      clock: () => now,
    );

    await controller.initiate(orderId: 'ord-1');

    expect(controller.hasValidQr, isFalse);
    expect(controller.qrValidationError, isNotNull);
    expect(controller.isPolling, isFalse);
    expect(controller.canVerifyManually, isFalse);
    controller.dispose();
  });

  test('ignores duplicate initiate calls while initiation is in flight', () async {
    final now = DateTime.utc(2026, 12, 21, 8, 0, 0);
    final completer = Completer<KhqrPayment>();
    final repo = _FakePaymentRepo(now.add(const Duration(minutes: 15)))
      ..nextInitiateCompleter = completer;
    final controller = KhqrPaymentController(
      paymentRepository: repo,
      clock: () => now,
    );

    final first = controller.initiate(orderId: 'ord-1');
    final duplicate = await controller.initiate(orderId: 'ord-1');

    expect(duplicate, isNull);
    expect(repo.initiateCalls, 1);

    completer.complete(repo._buildPayment());
    expect(await first, isNotNull);
    expect(controller.hasValidQr, isTrue);
    controller.dispose();
  });

  test('refreshStatus clears local expiry on extended expiry and recovers to PAID', () async {
    var now = DateTime.utc(2026, 12, 21, 8, 0, 0);
    final repo = _FakePaymentRepo(now.subtract(const Duration(seconds: 5)));
    final controller = KhqrPaymentController(
      paymentRepository: repo,
      clock: () => now,
    );

    await controller.initiate(orderId: 'ord-1');
    expect(controller.isExpired, isTrue);

    // Backend extends expiry -> clears local expired flag
    repo.expiresAtOnRefresh = now.add(const Duration(minutes: 10));
    await controller.refreshStatus();
    expect(controller.isExpired, isFalse);
    expect(controller.isTerminal, isFalse);

    // Backend reports PAID -> transitions cleanly
    repo.statusOnRefresh = PaymentStatus.paid;
    repo.orderStatusOnRefresh = 'PAID';
    await controller.refreshStatus();
    expect(controller.isPaid, isTrue);
    expect(controller.isTerminal, isTrue);
    controller.dispose();
  });
}
