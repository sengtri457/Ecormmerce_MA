enum PaymentStatus {
  pending,
  paid,
  failed,
  expired,
  refunded,
  unknown;

  static PaymentStatus fromString(String? raw) {
    switch (raw?.trim().toUpperCase()) {
      case 'PENDING':
        return PaymentStatus.pending;
      case 'PAID':
        return PaymentStatus.paid;
      case 'FAILED':
        return PaymentStatus.failed;
      case 'EXPIRED':
        return PaymentStatus.expired;
      case 'REFUNDED':
        return PaymentStatus.refunded;
      default:
        return PaymentStatus.unknown;
    }
  }

  String get apiValue => name.toUpperCase();
}

class KhqrPayment {
  final String paymentId;
  final String orderId;
  final String orderNumber;
  final String orderStatus;
  final PaymentStatus paymentStatus;
  final String provider;
  final double amount;
  final String currency;
  final double? exchangeRate;
  final String qrPayload;
  final String? md5;
  final String? deepLink;
  final String? providerTransactionId;
  final DateTime? expiresAt;
  final DateTime? verifiedAt;
  final String? failureReason;
  final DateTime? createdAt;

  const KhqrPayment({
    required this.paymentId,
    required this.orderId,
    required this.orderNumber,
    required this.orderStatus,
    required this.paymentStatus,
    this.provider = 'BAKONG_KHQR',
    required this.amount,
    this.currency = 'USD',
    this.exchangeRate,
    required this.qrPayload,
    this.md5,
    this.deepLink,
    this.providerTransactionId,
    this.expiresAt,
    this.verifiedAt,
    this.failureReason,
    this.createdAt,
  });

  bool get isPaid =>
      paymentStatus == PaymentStatus.paid ||
      orderStatus.toUpperCase() == 'PAID';

  bool get isExpired =>
      paymentStatus == PaymentStatus.expired ||
      orderStatus.toUpperCase() == 'EXPIRED';

  bool get isCancelled => orderStatus.toUpperCase() == 'CANCELLED';

  bool get isFailed => paymentStatus == PaymentStatus.failed;

  bool get isRefunded =>
      paymentStatus == PaymentStatus.refunded ||
      orderStatus.toUpperCase() == 'REFUNDED';

  bool get isTerminal =>
      isPaid || isExpired || isCancelled || isFailed || isRefunded;

  bool get hasDeepLink => deepLink != null && deepLink!.trim().isNotEmpty;

  factory KhqrPayment.fromJson(Map<String, dynamic> json) {
    return KhqrPayment(
      paymentId: json['paymentId']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber'] as String? ?? '',
      orderStatus: json['orderStatus']?.toString() ?? '',
      paymentStatus: PaymentStatus.fromString(
        json['paymentStatus']?.toString(),
      ),
      provider: json['provider'] as String? ?? 'BAKONG_KHQR',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'USD',
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble(),
      qrPayload: json['qrPayload'] as String? ?? '',
      md5: json['md5'] as String?,
      deepLink: json['deepLink'] as String?,
      providerTransactionId: json['providerTransactionId'] as String?,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
      verifiedAt: json['verifiedAt'] != null
          ? DateTime.tryParse(json['verifiedAt'].toString())
          : null,
      failureReason: json['failureReason'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}
