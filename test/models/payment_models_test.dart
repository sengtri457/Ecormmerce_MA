import 'package:ecormmerce_ma/models/payment_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Payment DTOs', () {
    test('PaymentStatus.fromString parses all backend values defensively', () {
      expect(PaymentStatus.fromString('PENDING'), PaymentStatus.pending);
      expect(PaymentStatus.fromString('paid'), PaymentStatus.paid);
      expect(PaymentStatus.fromString('FAILED'), PaymentStatus.failed);
      expect(PaymentStatus.fromString('EXPIRED'), PaymentStatus.expired);
      expect(PaymentStatus.fromString('REFUNDED'), PaymentStatus.refunded);
      expect(PaymentStatus.fromString('SOMETHING_ELSE'), PaymentStatus.unknown);
    });

    test('KhqrPayment.fromJson parses full KhqrPaymentResponse', () {
      final payment = KhqrPayment.fromJson({
        'paymentId': 'pay-uuid-1',
        'orderId': 'ord-uuid-1',
        'orderNumber': 'MA-20261221-001',
        'orderStatus': 'PENDING_PAYMENT',
        'paymentStatus': 'PENDING',
        'provider': 'BAKONG_KHQR',
        'amount': 108.0,
        'currency': 'USD',
        'exchangeRate': 4100.0,
        'qrPayload': '00020101021229180014khqr@bakong',
        'md5': 'abc123md5',
        'deepLink': 'bakong://pay?qr=test',
        'providerTransactionId': 'txn-99',
        'expiresAt': '2026-12-21T08:00:00Z',
        'verifiedAt': null,
        'failureReason': null,
        'createdAt': '2026-12-21T07:45:00Z',
      });

      expect(payment.paymentId, 'pay-uuid-1');
      expect(payment.orderId, 'ord-uuid-1');
      expect(payment.orderNumber, 'MA-20261221-001');
      expect(payment.paymentStatus, PaymentStatus.pending);
      expect(payment.amount, 108.0);
      expect(payment.currency, 'USD');
      expect(payment.hasDeepLink, isTrue);
      expect(payment.isTerminal, isFalse);

      final paid = KhqrPayment.fromJson({
        'paymentId': 'pay-uuid-1',
        'orderId': 'ord-uuid-1',
        'orderNumber': 'MA-20261221-001',
        'orderStatus': 'PAID',
        'paymentStatus': 'PAID',
        'amount': 108.0,
        'currency': 'USD',
        'qrPayload': 'payload',
      });
      expect(paid.isPaid, isTrue);
      expect(paid.isTerminal, isTrue);

      final expired = KhqrPayment.fromJson({
        'paymentId': 'pay-uuid-2',
        'orderId': 'ord-uuid-2',
        'orderNumber': 'MA-20261221-002',
        'orderStatus': 'EXPIRED',
        'paymentStatus': 'EXPIRED',
        'amount': 50.0,
        'currency': 'USD',
        'qrPayload': '',
      });
      expect(expired.isExpired, isTrue);
      expect(expired.isTerminal, isTrue);
    });
  });
}
