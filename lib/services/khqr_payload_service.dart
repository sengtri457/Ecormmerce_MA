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
