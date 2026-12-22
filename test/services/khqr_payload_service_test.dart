import 'package:ecormmerce_ma/services/khqr_payload_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khqr_sdk/khqr_sdk.dart';

import '../helpers/khqr_fixtures.dart';

void main() {
  const service = KhqrPayloadService();

  group('KhqrPayloadService.inspect', () {
    test('accepts a valid KHQR and decodes merchant, amount and currency', () {
      final qr = buildValidKhqrPayload(amount: 108.0);

      final parsed = service.inspect(
        qr,
        expectedAmount: 108.0,
        expectedCurrency: 'USD',
      );

      expect(parsed.isValid, isTrue, reason: parsed.validationError);
      expect(parsed.isStrictKhqrValid, isTrue);
      expect(parsed.merchantName, 'MA Atelier');
      expect(parsed.bakongAccountId, 'ma_atelier@aclb');
      expect(parsed.currency, KhqrCurrency.usd);
      expect(parsed.amount, closeTo(108.0, 0.001));
      expect(parsed.rawPayload, qr);
    });

    test('trims surrounding whitespace before validating', () {
      final qr = buildValidKhqrPayload();
      final parsed = service.inspect('  $qr \n');
      expect(parsed.isValid, isTrue);
      expect(parsed.rawPayload, qr);
    });

    test('rejects empty payload', () {
      final parsed = service.inspect('   ');
      expect(parsed.isValid, isFalse);
      expect(parsed.validationError, 'KHQR payload is empty.');
    });

    test('rejects placeholder / truncated payloads', () {
      final parsed = service.inspect('00020101021229180014khqr@bakong');
      expect(parsed.isValid, isFalse);
      expect(parsed.validationError, isNotNull);
    });

    test('rejects a tampered payload whose CRC no longer matches', () {
      final qr = buildValidKhqrPayload(amount: 108.0);
      // Flip the amount inside the payload but keep the old CRC.
      final tampered = qr.replaceFirst('108', '101');
      expect(tampered, isNot(qr));

      final parsed = service.inspect(tampered);
      expect(parsed.isValid, isFalse);
    });

    test('rejects when KHQR amount does not match order total', () {
      final qr = buildValidKhqrPayload(amount: 108.0);
      final parsed = service.inspect(qr, expectedAmount: 50.0);
      expect(parsed.isValid, isFalse);
      expect(parsed.validationError, 'KHQR amount does not match order total.');
    });

    test('tolerates sub-cent rounding differences on amount', () {
      final qr = buildValidKhqrPayload(amount: 108.0);
      final parsed = service.inspect(qr, expectedAmount: 108.004);
      expect(parsed.isValid, isTrue);
    });

    test('rejects when KHQR currency does not match order currency', () {
      final qr = buildValidKhqrPayload(currency: KhqrCurrency.usd);
      final parsed = service.inspect(qr, expectedCurrency: 'KHR');
      expect(parsed.isValid, isFalse);
      expect(
        parsed.validationError,
        'KHQR currency does not match order currency.',
      );
    });
  });

  group('KhqrPayloadService helpers', () {
    test('parseCurrency maps ISO alpha and numeric codes', () {
      expect(KhqrPayloadService.parseCurrency('usd'), KhqrCurrency.usd);
      expect(KhqrPayloadService.parseCurrency('840'), KhqrCurrency.usd);
      expect(KhqrPayloadService.parseCurrency(' KHR '), KhqrCurrency.khr);
      expect(KhqrPayloadService.parseCurrency('116'), KhqrCurrency.khr);
      expect(KhqrPayloadService.parseCurrency('EUR'), isNull);
      expect(KhqrPayloadService.parseCurrency(null), isNull);
    });

    test('calculateCrc16 matches the CRC embedded by khqr_sdk', () {
      final qr = buildValidKhqrPayload();
      final body = qr.substring(0, qr.length - 4);
      final crc = qr.substring(qr.length - 4).toUpperCase();
      expect(KhqrPayloadService.calculateCrc16(body), crc);
    });

    test('resolveQrTypeNumber grows with payload length', () {
      expect(KhqrPayloadService.resolveQrTypeNumber('a' * 100), 10);
      expect(KhqrPayloadService.resolveQrTypeNumber('a' * 260), 12);
      expect(KhqrPayloadService.resolveQrTypeNumber('a' * 2000), 30);
    });
  });
}
