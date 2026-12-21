import 'order_models.dart';

enum RefundStatus {
  requested('REQUESTED', 'Requested'),
  approved('APPROVED', 'Approved'),
  rejected('REJECTED', 'Rejected'),
  completed('COMPLETED', 'Completed');

  final String apiValue;
  final String label;

  const RefundStatus(this.apiValue, this.label);

  bool get isActive =>
      this == RefundStatus.requested || this == RefundStatus.approved;

  bool get isTerminal => this == RefundStatus.completed;

  bool get canResubmit => this == RefundStatus.rejected;

  static RefundStatus fromApiValue(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final status in RefundStatus.values) {
      if (status.apiValue == normalized) {
        return status;
      }
    }
    return RefundStatus.requested;
  }
}

class RefundModel {
  final String refundId;
  final String orderId;
  final String orderNumber;
  final String? paymentTransactionId;
  final String? customerId;
  final RefundStatus status;
  final OrderStatus? orderStatus;
  final String? paymentStatus;
  final double amount;
  final String currency;
  final String reason;
  final String? customerRefundAccount;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewNote;
  final String? payoutReference;
  final bool restockInventory;
  final DateTime? restockedAt;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RefundModel({
    required this.refundId,
    required this.orderId,
    required this.orderNumber,
    this.paymentTransactionId,
    this.customerId,
    required this.status,
    this.orderStatus,
    this.paymentStatus,
    required this.amount,
    this.currency = 'USD',
    required this.reason,
    this.customerRefundAccount,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewNote,
    this.payoutReference,
    this.restockInventory = false,
    this.restockedAt,
    this.completedAt,
    this.createdAt,
    this.updatedAt,
  });

  factory RefundModel.fromJson(Map<String, dynamic> json) {
    final rawOrderStatus = json['orderStatus']?.toString();
    return RefundModel(
      refundId: json['refundId']?.toString() ?? '',
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber'] as String? ?? '',
      paymentTransactionId: json['paymentTransactionId']?.toString(),
      customerId: json['customerId']?.toString(),
      status: RefundStatus.fromApiValue(json['status']?.toString()),
      orderStatus: rawOrderStatus != null && rawOrderStatus.trim().isNotEmpty
          ? OrderStatus.fromApiValue(rawOrderStatus)
          : null,
      paymentStatus: json['paymentStatus']?.toString(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'USD',
      reason: json['reason'] as String? ?? '',
      customerRefundAccount: json['customerRefundAccount'] as String?,
      reviewedBy: json['reviewedBy']?.toString(),
      reviewedAt: json['reviewedAt'] != null
          ? DateTime.tryParse(json['reviewedAt'].toString())
          : null,
      reviewNote: json['reviewNote'] as String?,
      payoutReference: json['payoutReference'] as String?,
      restockInventory: json['restockInventory'] as bool? ?? false,
      restockedAt: json['restockedAt'] != null
          ? DateTime.tryParse(json['restockedAt'].toString())
          : null,
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}
