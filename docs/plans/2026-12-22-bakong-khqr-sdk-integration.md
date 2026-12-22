# Bakong KHQR SDK (`khqr_sdk`) Integration Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use `superpowers:executing-plans` to implement this plan task-by-task.

**Goal:** Upgrade the existing backend-authoritative Bakong KHQR payment flow in `Ecormmerce_MA` to use `khqr_sdk: ^3.0.0` for NBC-compliant `KhqrCardWidget` rendering and client-side EMVCo/CRC-16 payload verification and metadata decoding, while retiring `qr_flutter`.

**Architecture:** The Spring Boot backend (`/api/v1/payments/khqr/{initiate,status,verify}`) remains the sole authority for QR generation, MD5 tracking, order currency, Bakong API verification, and payment expiry. A pure-Dart `KhqrPayloadService` encapsulates `KhqrSdk.verify()` and `KhqrSdk.decode()` behind an immutable `ParsedKhqrPayload` value object (preventing internal SDK types from leaking), `KhqrPaymentController` validates payloads before activating polling, and `KhqrPaymentScreen` renders the official `KhqrCardWidget` with responsive sizing, decoded merchant metadata, and an error/regenerate overlay.

**Tech Stack:** Flutter `3.41.6` / Dart `3.11.4`, `khqr_sdk: ^3.0.0` (resolves `3.0.0` now; unlocks `3.1.0` automatically after a future Flutter `>=3.47.0` / Dart `>=3.13.0` upgrade with identical public API), `url_launcher: ^6.3.1`, `dio: ^5.8.0`, `flutter_test`.

---

## Verified Constraints & Pitfalls to Watch

1. **SDK Version Constraint (`3.0.0` vs `3.1.0`):** `khqr_sdk 3.1.0` requires `sdk: ^3.13.0` and `flutter: >=3.47.0` solely for Flutter 3.47's standalone `material_ui` package. Using `khqr_sdk: ^3.0.0` resolves `3.0.0` cleanly on Flutter `3.41.6` / Dart `3.11.4` (`crypto: 3.0.7`, `http: 1.6.0`, `intl: 0.20.2` already match `pubspec.lock`).
2. **Backend Contract Invariants (Do Not Break):**
   - Never pass a mismatched `currency` to `POST /api/v1/payments/khqr/initiate` (continue omitting `currency` in `lib/controllers/khqr_payment_controller.dart:117`).
   - Keep polling interval & verify cooldown at `>= 3500ms` (`429 RATE_LIMIT_EXCEEDED` backs off `5000ms`), and stop all timers on `dispose()`, expiry, or terminal state (`PAID`, `EXPIRED`, `CANCELLED`, `FAILED`, `REFUNDED`).
3. **Do NOT pass `duration` to `KhqrCardWidget`:** Passing `duration` spawns an unmanaged `Future.delayed(1s)` loop (which breaks `tester.pumpAndSettle()`) and draws a 30×30 raw-seconds circle over the QR center. Keep `KhqrPaymentController` as the single source of truth for the `MM:SS` countdown.
4. **`KhqrCardWidget` Fixed QR Version (`qrTypeNumber: 10`):** `KhqrCardWidget` defaults to `QrCode(10, QrErrorCorrectLevel.M)` (~213 byte limit). Long EMVCo payloads can throw `InputTooLongException`. Always compute `qrTypeNumber` dynamically via `KhqrPayloadService.resolveQrTypeNumber(...)`.
5. **Tag `99` Compatibility:** `KhqrSdk.verify()` enforces EMVCo Tag `99` (timestamp) on dynamic QRs (Tag `01=12` / Tag `54`). If the backend ever emits a valid CRC-16 dynamic KHQR without Tag `99`, `KhqrPayloadService` falls back to validating EMVCo CRC-16/CCITT-FALSE + decoded mandatory fields (`payloadFormatIndicator == '01'`, `countryCode == 'KH'`, `bakongAccountID`, `merchantName`) so real bank-scannable QRs are never falsely blocked, while corrupt/tampered QRs are still strictly rejected.
6. **Barrel File & Casing Quirks in `khqr_sdk`:** `package:khqr_sdk/khqr_sdk.dart` exports `KhqrSdk`, `IndividualInfo`, `MerchantInfo`, `SourceInfo`, `KhqrCurrency`, `KhqrCardWidget`, and `QrErrorCorrectLevel`—it does **not** export `DecodeQrData` or `CrcValidation`. Access decoded fields via type inference inside `KhqrPayloadService`. Note `DecodeQrData.bakongAccountID` (capital `ID`) vs `IndividualInfo.bakongAccountId` (lowercase `d`).
7. **Test Fixture Expiry Check:** `KhqrSdk.generateIndividual()` rejects past `expirationTimestamp` values (`ErrorCode.khqrExpired`). Always generate test fixtures using `DateTime.now().add(const Duration(minutes: 15)).millisecondsSinceEpoch`.
8. **Git Hygiene:** The working tree may contain unrelated modifications (such as `lib/core/network/api_client.dart` and `test/core/api_client_test.dart`). Stage only KHQR-related files explicitly in each commit.

---

## Bite-Sized Implementation Tasks

### Task 1: Add `khqr_sdk: ^3.0.0` Dependency

**Files:**
- Modify: `pubspec.yaml:40-45`

*(Keep `qr_flutter: ^4.1.0` temporarily until Task 5 removes the last `QrImageView` import so every intermediate commit compiles and passes tests.)*

**Step 1: Add `khqr_sdk: ^3.0.0` to `pubspec.yaml`**

In `pubspec.yaml:40-45`, add `khqr_sdk: ^3.0.0` under `dependencies`:

```yaml
  dio: ^5.8.0
  supabase_flutter: ^2.8.0
  khqr_sdk: ^3.0.0
  qr_flutter: ^4.1.0
  uuid: ^4.5.1
  url_launcher: ^6.3.1
```

**Step 2: Resolve dependencies and verify existing payment tests remain green**

Run:
```powershell
flutter pub get; flutter test test/models/payment_models_test.dart test/repositories/payment_repository_test.dart
```
Expected: `khqr_sdk 3.0.0` resolves cleanly with zero version conflicts; all tests PASS.

**Step 3: Commit**

```powershell
git add pubspec.yaml pubspec.lock
git commit -m "chore(deps): add khqr_sdk ^3.0.0 for Bakong KHQR integration"
```

---

### Task 2: Build `KhqrPayloadService` & `ParsedKhqrPayload` (TDD)

**Files:**
- Create: `lib/services/khqr_payload_service.dart`
- Test: `test/services/khqr_payload_service_test.dart`

**Step 1: Write the failing unit test (`test/services/khqr_payload_service_test.dart`)**

```dart
import 'package:ecormmerce_ma/services/khqr_payload_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khqr_sdk/khqr_sdk.dart';

String _generateDynamicKhqr({
  required double amount,
  KhqrCurrency currency = KhqrCurrency.usd,
  String merchantName = 'MA Atelier',
  String merchantCity = 'Phnom Penh',
  String bakongAccountId = 'ma_atelier@bakong',
  String? billNumber = 'MA-20261222-001',
}) {
  final expiresAt = DateTime.now()
      .add(const Duration(minutes: 15))
      .millisecondsSinceEpoch;
  final response = KhqrSdk.generateIndividual(
    IndividualInfo(
      bakongAccountId: bakongAccountId,
      merchantName: merchantName,
      merchantCity: merchantCity,
      currency: currency,
      amount: amount,
      billNumber: billNumber,
      expirationTimestamp: expiresAt,
    ),
  );
  expect(response.isSuccess, isTrue, reason: response.status.message);
  return response.data!.qr;
}

void main() {
  const service = KhqrPayloadService();

  group('KhqrPayloadService', () {
    test('verifies and decodes a valid dynamic USD KHQR payload', () {
      final qr = _generateDynamicKhqr(amount: 108.50, currency: KhqrCurrency.usd);

      final parsed = service.inspect(
        qr,
        expectedAmount: 108.50,
        expectedCurrency: 'USD',
      );

      expect(parsed.isValid, isTrue);
      expect(parsed.isStrictKhqrValid, isTrue);
      expect(parsed.merchantName, 'MA Atelier');
      expect(parsed.merchantCity, 'Phnom Penh');
      expect(parsed.bakongAccountId, 'ma_atelier@bakong');
      expect(parsed.billNumber, 'MA-20261222-001');
      expect(parsed.currency, KhqrCurrency.usd);
      expect(parsed.amount, 108.50);
      expect(parsed.validationError, isNull);
    });

    test('verifies and decodes a valid dynamic KHR KHQR payload', () {
      final qr = _generateDynamicKhqr(
        amount: 410000,
        currency: KhqrCurrency.khr,
      );

      final parsed = service.inspect(
        qr,
        expectedAmount: 410000,
        expectedCurrency: 'KHR',
      );

      expect(parsed.isValid, isTrue);
      expect(parsed.currency, KhqrCurrency.khr);
      expect(parsed.amount, 410000);
    });

    test('rejects empty or CRC-tampered payloads', () {
      expect(service.inspect('   ').isValid, isFalse);

      final validQr = _generateDynamicKhqr(amount: 50.0);
      final tampered =
          '${validQr.substring(0, validQr.length - 1)}${validQr.endsWith('0') ? '1' : '0'}';
      final result = service.inspect(tampered);

      expect(result.isValid, isFalse);
      expect(result.validationError, isNotNull);
    });

    test('rejects amount or currency mismatch against backend payment metadata', () {
      final qr = _generateDynamicKhqr(amount: 108.0, currency: KhqrCurrency.usd);

      final wrongAmount = service.inspect(
        qr,
        expectedAmount: 99.0,
        expectedCurrency: 'USD',
      );
      expect(wrongAmount.isValid, isFalse);
      expect(wrongAmount.validationError, contains('amount'));

      final wrongCurrency = service.inspect(
        qr,
        expectedAmount: 108.0,
        expectedCurrency: 'KHR',
      );
      expect(wrongCurrency.isValid, isFalse);
      expect(wrongCurrency.validationError, contains('currency'));
    });

    test('accepts CRC-16 valid dynamic KHQR missing optional Tag 99 timestamp', () {
      // Build a real EMVCo dynamic KHQR body without Tag 99 and append valid CRC-16.
      const bodyWithoutCrc =
          '00020101021229210017ma_atelier@bakong5204599953038405406108.005802KH5910MA Atelier6010Phnom Penh6304';
      final crc = KhqrPayloadService.calculateCrc16(bodyWithoutCrc);
      final legacyQr = '$bodyWithoutCrc$crc';

      final parsed = service.inspect(
        legacyQr,
        expectedAmount: 108.0,
        expectedCurrency: 'USD',
      );

      expect(parsed.isValid, isTrue);
      expect(parsed.isStrictKhqrValid, isFalse);
      expect(parsed.merchantName, 'MA Atelier');
      expect(parsed.currency, KhqrCurrency.usd);
      expect(parsed.amount, 108.0);
    });

    test('parseCurrency maps ISO codes and numeric codes defensively', () {
      expect(KhqrPayloadService.parseCurrency('USD'), KhqrCurrency.usd);
      expect(KhqrPayloadService.parseCurrency('840'), KhqrCurrency.usd);
      expect(KhqrPayloadService.parseCurrency('khr'), KhqrCurrency.khr);
      expect(KhqrPayloadService.parseCurrency('116'), KhqrCurrency.khr);
      expect(KhqrPayloadService.parseCurrency('EUR'), isNull);
      expect(KhqrPayloadService.parseCurrency(null), isNull);
    });

    test('resolveQrTypeNumber scales QR version for long payloads safely', () {
      expect(KhqrPayloadService.resolveQrTypeNumber('0' * 150), 10);
      expect(KhqrPayloadService.resolveQrTypeNumber('0' * 240), 12);
      expect(KhqrPayloadService.resolveQrTypeNumber('0' * 320), 14);
      expect(KhqrPayloadService.resolveQrTypeNumber('0' * 400), 16);
      expect(KhqrPayloadService.resolveQrTypeNumber('0' * 550), 20);
    });
  });
}
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/services/khqr_payload_service_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:ecormmerce_ma/services/khqr_payload_service.dart'`.

**Step 3: Implement `lib/services/khqr_payload_service.dart`**

```dart
import 'dart:convert';
import 'package:khqr_sdk/khqr_sdk.dart';

class ParsedKhqrPayload {
  final String rawPayload;
  final bool isValid;
  final bool isStrictKhqrValid;
  final String? merchantName;
  final String? merchantCity;
  final String? bakongAccountId;
  final String? billNumber;
  final KhqrCurrency? currency;
  final double? amount;
  final int? expirationTimestampMs;
  final String? validationError;

  const ParsedKhqrPayload({
    required this.rawPayload,
    required this.isValid,
    this.isStrictKhqrValid = false,
    this.merchantName,
    this.merchantCity,
    this.bakongAccountId,
    this.billNumber,
    this.currency,
    this.amount,
    this.expirationTimestampMs,
    this.validationError,
  });

  const ParsedKhqrPayload.invalid({
    required this.rawPayload,
    required String this.validationError,
  }) : isValid = false,
       isStrictKhqrValid = false,
       merchantName = null,
       merchantCity = null,
       bakongAccountId = null,
       billNumber = null,
       currency = null,
       amount = null,
       expirationTimestampMs = null;
}

class KhqrPayloadService {
  const KhqrPayloadService();

  static final RegExp _crcSuffixPattern = RegExp(r'6304[A-Fa-f0-9]{4}$');

  static KhqrCurrency? parseCurrency(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    switch (normalized) {
      case 'USD':
      case '840':
        return KhqrCurrency.usd;
      case 'KHR':
      case '116':
        return KhqrCurrency.khr;
      default:
        return null;
    }
  }

  /// Picks a QR type number (version) large enough for [qrPayload] at
  /// [QrErrorCorrectLevel.M] so [KhqrCardWidget] never throws
  /// `InputTooLongException` on long EMVCo strings.
  static int resolveQrTypeNumber(String qrPayload) {
    final byteLength = utf8.encode(qrPayload).length;
    if (byteLength <= 200) return 10;
    if (byteLength <= 275) return 12;
    if (byteLength <= 350) return 14;
    if (byteLength <= 435) return 16;
    if (byteLength <= 650) return 20;
    if (byteLength <= 980) return 25;
    return 30;
  }

  /// Standard EMVCo CRC-16/CCITT-FALSE (poly 0x1021, init 0xFFFF).
  static String calculateCrc16(String payloadWithoutCrcValue) {
    var crc = 0xFFFF;
    for (final byte in utf8.encode(payloadWithoutCrcValue)) {
      crc ^= (byte & 0xFF) << 8;
      for (var bit = 0; bit < 8; bit++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  ParsedKhqrPayload inspect(
    String qrPayload, {
    double? expectedAmount,
    String? expectedCurrency,
  }) {
    final trimmed = qrPayload.trim();
    if (trimmed.isEmpty) {
      return const ParsedKhqrPayload.invalid(
        rawPayload: '',
        validationError: 'KHQR payload is empty.',
      );
    }

    final strictValid = KhqrSdk.verify(trimmed).isValid;
    if (!strictValid && !_hasValidCrc16(trimmed)) {
      return ParsedKhqrPayload.invalid(
        rawPayload: trimmed,
        validationError: 'Invalid KHQR payload checksum or format.',
      );
    }

    final decodedRes = KhqrSdk.decode(trimmed);
    final data = decodedRes.data;
    if (decodedRes.isError || data == null) {
      return ParsedKhqrPayload.invalid(
        rawPayload: trimmed,
        validationError:
            decodedRes.status.message ?? 'Unable to decode KHQR payload.',
      );
    }

    final merchantName = _cleanOptional(data.merchantName);
    final merchantCity = _cleanOptional(data.merchantCity);
    final bakongAccountId = _cleanOptional(data.bakongAccountID);
    final billNumber = _cleanOptional(data.billNumber);
    final parsedCurrency = parseCurrency(data.transactionCurrency);
    final parsedAmount = data.transactionAmount != null
        ? double.tryParse(data.transactionAmount!.trim())
        : null;
    final expirationMs = data.expirationTimestamp != null
        ? int.tryParse(data.expirationTimestamp!.trim())
        : null;

    if (!strictValid) {
      final hasCoreEmvFields =
          data.payloadFormatIndicator == '01' &&
          data.countryCode?.toUpperCase() == 'KH' &&
          bakongAccountId != null &&
          merchantName != null;
      if (!hasCoreEmvFields) {
        return ParsedKhqrPayload.invalid(
          rawPayload: trimmed,
          validationError: 'Incomplete EMVCo KHQR payload.',
        );
      }
    }

    if (expectedCurrency != null && parsedCurrency != null) {
      final targetCurrency = parseCurrency(expectedCurrency);
      if (targetCurrency != null && parsedCurrency != targetCurrency) {
        return ParsedKhqrPayload.invalid(
          rawPayload: trimmed,
          validationError: 'KHQR currency does not match order currency.',
        );
      }
    }

    if (expectedAmount != null && expectedAmount > 0 && parsedAmount != null) {
      if ((parsedAmount - expectedAmount).abs() > 0.01) {
        return ParsedKhqrPayload.invalid(
          rawPayload: trimmed,
          validationError: 'KHQR amount does not match order total.',
        );
      }
    }

    return ParsedKhqrPayload(
      rawPayload: trimmed,
      isValid: true,
      isStrictKhqrValid: strictValid,
      merchantName: merchantName,
      merchantCity: merchantCity,
      bakongAccountId: bakongAccountId,
      billNumber: billNumber,
      currency: parsedCurrency,
      amount: parsedAmount,
      expirationTimestampMs: expirationMs,
    );
  }

  bool _hasValidCrc16(String qr) {
    if (!_crcSuffixPattern.hasMatch(qr) || qr.length < 12) {
      return false;
    }
    final expectedCrc = qr.substring(qr.length - 4).toUpperCase();
    final body = qr.substring(0, qr.length - 4);
    return calculateCrc16(body) == expectedCrc;
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
  }
}
```

**Step 4: Run test to verify it passes**

Run: `flutter test test/services/khqr_payload_service_test.dart`
Expected: PASS (all 7 tests pass).

**Step 5: Commit**

```powershell
git add lib/services/khqr_payload_service.dart test/services/khqr_payload_service_test.dart
git commit -m "feat(payment): add KhqrPayloadService using khqr_sdk verify and decode"
```

---

### Task 3: Add Shared Valid-KHQR Test Fixture Helper

**Files:**
- Create: `test/helpers/khqr_test_fixtures.dart`

**Step 1: Create `test/helpers/khqr_test_fixtures.dart`**

DRY helper used by controller, screen, and E2E tests so all fakes emit real CRC-valid EMVCo payloads via `khqr_sdk` (and always use a future `expirationTimestamp` so `TimeStamp` never throws `khqrExpired`):

```dart
import 'package:khqr_sdk/khqr_sdk.dart';

String buildValidTestKhqr({
  double amount = 108.0,
  KhqrCurrency currency = KhqrCurrency.usd,
  String merchantName = 'MA Atelier',
  String merchantCity = 'Phnom Penh',
  String bakongAccountId = 'ma_atelier@bakong',
  String? billNumber = 'MA-20261221-001',
}) {
  final futureExpiry = DateTime.now()
      .add(const Duration(minutes: 15))
      .millisecondsSinceEpoch;
  final response = KhqrSdk.generateIndividual(
    IndividualInfo(
      bakongAccountId: bakongAccountId,
      merchantName: merchantName,
      merchantCity: merchantCity,
      currency: currency,
      amount: amount > 0 ? amount : null,
      billNumber: billNumber,
      expirationTimestamp: amount > 0 ? futureExpiry : null,
    ),
  );
  if (response.isError || response.data == null) {
    throw StateError(
      'Failed to build test KHQR payload: ${response.status.message}',
    );
  }
  return response.data!.qr;
}
```

**Step 2: Commit**

```powershell
git add test/helpers/khqr_test_fixtures.dart
git commit -m "test(payment): add shared valid KHQR test fixture generator"
```

---

### Task 4: Wire `KhqrPayloadService` into `KhqrPaymentController` & `AppDependencies` (TDD)

**Files:**
- Modify: `lib/controllers/khqr_payment_controller.dart:1-268`
- Modify: `lib/core/di/app_scope.dart:31-120`
- Modify: `test/controllers/khqr_payment_controller_test.dart:1-146`

**Step 1: Update and add failing tests in `test/controllers/khqr_payment_controller_test.dart`**

Update `_FakePaymentRepo` to use `buildValidTestKhqr(amount: 108.0)` by default (with an optional `qrPayloadOverride` parameter), assert `controller.hasValidQr == true` and `controller.parsedQr?.merchantName == 'MA Atelier'`, and add a third test verifying invalid QR rejection:

```dart
  testWidgets('flags invalid QR payload and does not start polling', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 22, 8, 0, 0);
    final repo = _FakePaymentRepo(
      now.add(const Duration(minutes: 15)),
      qrPayloadOverride: 'not-a-valid-khqr-string',
    );
    final controller = KhqrPaymentController(
      paymentRepository: repo,
      clock: () => now,
    );

    await controller.initiate(orderId: 'ord-1');

    expect(controller.payment, isNotNull);
    expect(controller.hasValidQr, isFalse);
    expect(controller.qrValidationError, isNotNull);
    expect(controller.isPolling, isFalse);
    expect(controller.canVerifyManually, isFalse);

    await tester.pump(const Duration(seconds: 10));
    expect(repo.verifyCalls, 0);

    controller.dispose();
  });
```

**Step 2: Run test to verify it fails**

Run: `flutter test test/controllers/khqr_payment_controller_test.dart`
Expected: FAIL — `hasValidQr`, `parsedQr`, `qrValidationError` getters do not exist on `KhqrPaymentController`.

**Step 3: Update `lib/controllers/khqr_payment_controller.dart` and `lib/core/di/app_scope.dart`**

In `lib/controllers/khqr_payment_controller.dart`:
- Import `../services/khqr_payload_service.dart`.
- Add `final KhqrPayloadService _khqrPayloadService;` constructor parameter defaulting to `const KhqrPayloadService()`.
- Add state field `ParsedKhqrPayload? _parsedQr;` and getters:
  ```dart
  ParsedKhqrPayload? get parsedQr => _parsedQr;
  bool get hasValidQr => _parsedQr?.isValid ?? false;
  String? get qrValidationError =>
      (_parsedQr != null && !_parsedQr!.isValid)
          ? _parsedQr!.validationError
          : null;
  ```
- Add helper `_inspectPaymentPayload(KhqrPayment payment)`:
  ```dart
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
  ```
- In `initiate()`:
  - Reset `_parsedQr = null;` before request.
  - After `_payment = res;`, call `_inspectPaymentPayload(res);`.
  - If `alreadyExpired` or `isTerminal` or `!hasValidQr`, call `_stopTimers()` (do not poll a corrupted QR).
  - Otherwise start countdown & schedule poll at `_pollInterval`.
- Update `canVerifyManually` to also require `hasValidQr`.
- In `refreshStatus()` and `verifyNow()`, refresh `_inspectPaymentPayload(res)` when `res.qrPayload != _parsedQr?.rawPayload`.

In `lib/core/di/app_scope.dart`:
- Import `../../services/khqr_payload_service.dart`.
- Add `final KhqrPayloadService khqrPayloadService;` (default `const KhqrPayloadService()`) to `AppDependencies`.
- Pass `khqrPayloadService: khqrPayloadService` inside `createKhqrPaymentController(...)`.

**Step 4: Run tests to verify they pass**

Run: `flutter test test/controllers/khqr_payment_controller_test.dart`
Expected: PASS (all 3 tests pass).

**Step 5: Commit**

```powershell
git add lib/controllers/khqr_payment_controller.dart lib/core/di/app_scope.dart test/controllers/khqr_payment_controller_test.dart
git commit -m "feat(payment): validate KHQR payloads in KhqrPaymentController via khqr_sdk"
```

---

### Task 5: Migrate `KhqrPaymentScreen` to NBC `KhqrCardWidget`, Update Tests, and Retire `qr_flutter` (TDD)

**Files:**
- Modify: `lib/screens/payment/khqr_payment_screen.dart:1-560`
- Modify: `test/helpers/fake_app_dependencies.dart:1022-1055`
- Modify: `test/screens/khqr_payment_screen_test.dart:1-182`
- Modify: `test/integration/customer_journey_e2e_test.dart:17-148`
- Modify: `pubspec.yaml:40-46` (remove `qr_flutter: ^4.1.0`)

**Step 1: Update widget & E2E tests first (RED phase)**

1. In `test/helpers/fake_app_dependencies.dart:1027-1044`:
   - Import `khqr_test_fixtures.dart`.
   - Replace hardcoded `'00020101021229180014khqr@bakong'` in `FakePaymentRepository._buildPayment` with:
     ```dart
     final amount = order?.totalAmount ?? 100.0;
     final currency = order?.currency ?? 'USD';
     final qrPayload = buildValidTestKhqr(
       amount: amount,
       currency: currency.toUpperCase() == 'KHR'
           ? KhqrCurrency.khr
           : KhqrCurrency.usd,
       billNumber: order?.orderNumber ?? orderId,
     );
     ```
2. In `test/screens/khqr_payment_screen_test.dart`:
   - Replace `package:qr_flutter/qr_flutter.dart` import with `package:khqr_sdk/khqr_sdk.dart` and `../helpers/khqr_test_fixtures.dart`.
   - Update `_FakePaymentRepo` to accept `String? qrPayloadOverride` and `double? exchangeRate`, defaulting `qrPayload` to `buildValidTestKhqr(amount: 108.0, merchantName: 'MA Atelier', billNumber: 'MA-20261221-001')`.
   - Update assertions in the main happy-path test:
     - `expect(find.byType(KhqrCardWidget), findsOneWidget);`
     - `expect(find.text('MA Atelier'), findsOneWidget);`
     - `expect(find.text('108'), findsOneWidget);`
     - `expect(find.text('USD'), findsOneWidget);`
     - `expect(find.textContaining('Expires in '), findsOneWidget);`
     - `expect(find.text('Estimated Ship Date: 2026-12-22'), findsOneWidget);`
     - Keep `OPEN IN BAKONG`, `CHECK PAYMENT STATUS` -> `PaymentSuccessScreen`, ship date, refund policy, zero GPS/courier checks intact.
   - Add a new widget test: `'KhqrPaymentScreen renders KhqrCardWidget error overlay and regenerates on invalid QR payload'` that passes `qrPayloadOverride: 'corrupt-qr'`, verifies `KhqrCardWidget` has `isError: true`, verifies `'REGENERATE QR'` appears, disables `'OPEN IN BAKONG'`, and confirms tapping `'REGENERATE QR'` calls `initiateKhqr` again.
   - Add a widget test verifying informational KHR equivalent text appears when `exchangeRate: 4100.0` is returned on a USD payment (`'≈ 442,800 KHR'`).
3. In `test/integration/customer_journey_e2e_test.dart`:
   - Replace `import 'package:qr_flutter/qr_flutter.dart';` with `import 'package:khqr_sdk/khqr_sdk.dart';`.
   - Replace `expect(find.byType(QrImageView), findsOneWidget);` with `expect(find.byType(KhqrCardWidget), findsOneWidget);`.

**Step 2: Run tests to verify they fail**

Run: `flutter test test/screens/khqr_payment_screen_test.dart test/integration/customer_journey_e2e_test.dart`
Expected: FAIL — `KhqrPaymentScreen` still renders `QrImageView`, not `KhqrCardWidget`.

**Step 3: Upgrade `lib/screens/payment/khqr_payment_screen.dart` to `KhqrCardWidget` & remove `qr_flutter`**

In `lib/screens/payment/khqr_payment_screen.dart`:
- Replace `import 'package:qr_flutter/qr_flutter.dart';` with:
  ```dart
  import 'package:khqr_sdk/khqr_sdk.dart';
  import '../../services/khqr_payload_service.dart';
  ```
- In `_buildActiveQrBody(KhqrPaymentController controller, KhqrPayment payment)`:
  - Read `final settings = AppScope.of(context).storefrontController.settings;`
  - Resolve decoded card inputs:
    ```dart
    final parsed = controller.parsedQr;
    final hasValidQr = controller.hasValidQr;
    final khqrCurrency =
        parsed?.currency ?? KhqrPayloadService.parseCurrency(payment.currency);
    final receiverName = parsed?.merchantName ?? settings.storeName;
    final qrTypeNumber = hasValidQr
        ? KhqrPayloadService.resolveQrTypeNumber(payment.qrPayload)
        : 10;
    final khrEquivalent = _formatKhrEquivalent(payment);
    ```
  - Render compact Order Number + `Expires in MM:SS` header strip above the card.
  - Render `KhqrCardWidget` inside a `LayoutBuilder` clamping `cardWidth = constraints.maxWidth.clamp(220.0, 310.0)`:
    ```dart
    LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth < 220.0
            ? constraints.maxWidth
            : (constraints.maxWidth > 310.0 ? 310.0 : constraints.maxWidth);
        return KhqrCardWidget(
          width: cardWidth,
          qr: hasValidQr ? payment.qrPayload : 'No Content',
          qrTypeNumber: qrTypeNumber,
          qrErrorCorrectLevel: QrErrorCorrectLevel.M,
          receiverName: receiverName,
          amount: payment.amount,
          currency: khqrCurrency,
          keepIntegerDecimal:
              payment.currency.toUpperCase() == 'USD' &&
              payment.amount != payment.amount.toInt(),
          showEmptyAmount: false,
          showCurrencySymbol: true,
          showCurrencyLabel: true,
          alwaysShowBakongIcon: false,
          isDark: false,
          showShadow: true,
          isLoading: controller.isInitiating,
          isError: !hasValidQr,
          errorOverlay: !hasValidQr
              ? _buildQrCardErrorOverlay(controller)
              : null,
        );
      },
    )
    ```
  - Add `_buildQrCardErrorOverlay(KhqrPaymentController controller)` showing an alert icon, `controller.qrValidationError ?? 'Invalid KHQR payload.'`, and an elevated `'REGENERATE QR'` button calling `controller.initiate(orderId: widget.order.orderId)`.
  - Add `_formatKhrEquivalent(KhqrPayment payment)` returning `'≈ 442,800 KHR'` (thousand-comma formatted rounded integer) when `payment.currency.toUpperCase() == 'USD' && payment.exchangeRate != null && payment.exchangeRate! > 0`.
  - Render optional informational KHR line, optional decoded `merchantCity` / `billNumber` caption, `'Scan with Bakong or any supported KHQR banking app.'`, and `'Estimated Ship Date: ...'`.
  - Only show `'OPEN IN BAKONG'` when `payment.hasDeepLink && hasValidQr`.
- Remove `qr_flutter: ^4.1.0` from `pubspec.yaml:42` and run `flutter pub get`.

**Step 4: Run tests to verify they pass**

Run:
```powershell
flutter pub get; flutter test test/screens/khqr_payment_screen_test.dart test/integration/customer_journey_e2e_test.dart
```
Expected: PASS (all widget and E2E journey tests pass cleanly with zero pending-timer errors).

**Step 5: Commit**

```powershell
git add pubspec.yaml pubspec.lock lib/screens/payment/khqr_payment_screen.dart test/helpers/fake_app_dependencies.dart test/screens/khqr_payment_screen_test.dart test/integration/customer_journey_e2e_test.dart
git commit -m "feat(payment): render NBC KhqrCardWidget via khqr_sdk and retire qr_flutter"
```

---

### Task 6: Add Android/iOS Deep-Link Visibility & Full Regression Verification

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml:40-46`
- Modify: `ios/Runner/Info.plist:26-30`

**Step 1: Add Bakong URL scheme queries for `url_launcher`**

In `android/app/src/main/AndroidManifest.xml:40-46`, inside `<queries>`:

```xml
    <queries>
        <intent>
            <action android:name="android.intent.action.PROCESS_TEXT"/>
            <data android:mimeType="text/plain"/>
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="bakong"/>
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW"/>
            <data android:scheme="https"/>
        </intent>
    </queries>
```

In `ios/Runner/Info.plist:26-28`, add:

```xml
	<key>LSApplicationQueriesSchemes</key>
	<array>
		<string>bakong</string>
	</array>
```

**Step 2: Run full static analysis, reference check, and complete test suite**

Run:
```powershell
flutter analyze; flutter test; Select-String -Path 'lib\**\*.dart','test\**\*.dart' -Pattern 'qr_flutter|QrImageView'
```
Expected:
- `flutter analyze`: `No issues found!`
- `flutter test`: All unit, widget, and E2E tests PASS.
- `Select-String`: 0 matches for `qr_flutter` or `QrImageView`.

**Step 3: Commit**

```powershell
git add android/app/src/main/AndroidManifest.xml ios/Runner/Info.plist
git commit -m "chore(mobile): declare bakong deep-link query schemes for Android and iOS"
```

---

## Re-plan If:
- `flutter pub get` hits a transitive version conflict with `khqr_sdk: ^3.0.0` (e.g., `flutter_svg`, `pretty_qr_code`, `auto_size_text`, or `intl`).
- `KhqrCardWidget` fails to load bundled `khqr_sdk` SVG/PNG assets or `NunitoSans` font in headless `flutter test` without explicit asset bundling adjustments.
- Testing against the live Spring Boot backend reveals a `KhqrPaymentResponse` JSON field or `qrPayload` format not handled by `KhqrPayloadService.inspect()`.
