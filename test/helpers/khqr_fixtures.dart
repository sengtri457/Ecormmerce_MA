import 'package:khqr_sdk/khqr_sdk.dart';

/// Builds a real, CRC-valid Bakong KHQR string via `khqr_sdk` so tests exercise
/// the same validation path as production (`KhqrPayloadService.inspect`).
///
/// Use this instead of hand-written placeholder payloads: the payment
/// controller refuses to poll or verify against payloads that fail
/// KHQR verification.
String buildValidKhqrPayload({
  double amount = 108.0,
  KhqrCurrency currency = KhqrCurrency.usd,
  String merchantName = 'MA Atelier',
  String bakongAccountId = 'ma_atelier@aclb',
  String billNumber = 'MA-20261221-001',
}) {
  final res = KhqrSdk.generateIndividual(
    IndividualInfo(
      bakongAccountId: bakongAccountId,
      merchantName: merchantName,
      merchantCity: 'Phnom Penh',
      currency: currency,
      amount: amount,
      billNumber: billNumber,
      expirationTimestamp: DateTime.now()
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch,
    ),
  );
  final qr = res.data?.qr;
  if (res.isError || qr == null || qr.isEmpty) {
    throw StateError(
      'khqr_sdk failed to build test KHQR: ${res.status.message}',
    );
  }
  return qr;
}
