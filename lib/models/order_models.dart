import 'checkout_models.dart';
import 'payment_method.dart';

enum OrderStatus {
  paymentPending('PAYMENT_PENDING', 'Pending payment'),
  paid('PAID', 'Paid'),
  processing('PROCESSING', 'Processing'),
  readyForPickup('READY_FOR_PICKUP', 'Ready for pickup'),
  dispatched('DISPATCHED', 'Dispatched'),
  outForDelivery('OUT_FOR_DELIVERY', 'Out for delivery'),
  delivered('DELIVERED', 'Delivered'),
  cancelled('CANCELLED', 'Cancelled'),
  refunded('REFUNDED', 'Refunded');

  final String apiValue;
  final String label;

  const OrderStatus(this.apiValue, this.label);

  /// What the status means to the shopper. [label] is the shop's own name for it.
  String get headline => switch (this) {
    paymentPending => 'Waiting for payment',
    paid => 'Payment received',
    processing => "We're preparing your order",
    readyForPickup => 'Packed, waiting for the courier',
    dispatched => 'The courier has your order',
    outForDelivery => 'On its way to you',
    delivered => 'Delivered',
    cancelled => 'Order cancelled',
    refunded => 'Order refunded',
  };

  /// Only until the order leaves the shop.
  bool get isShipDateApplicable =>
      this == OrderStatus.paymentPending ||
      this == OrderStatus.paid ||
      this == OrderStatus.processing ||
      this == OrderStatus.readyForPickup;

  bool get isFinished =>
      this == OrderStatus.delivered ||
      this == OrderStatus.cancelled ||
      this == OrderStatus.refunded;

  bool get isRefundEligibleStatus =>
      this == OrderStatus.paid ||
      this == OrderStatus.processing ||
      this == OrderStatus.readyForPickup ||
      this == OrderStatus.delivered;

  static OrderStatus fromApiValue(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    if (normalized == null || normalized.isEmpty) {
      return OrderStatus.paymentPending;
    }
    if (normalized == 'PENDING_PAYMENT') {
      return OrderStatus.paymentPending;
    }
    for (final status in OrderStatus.values) {
      if (status.apiValue == normalized) {
        return status;
      }
    }
    return OrderStatus.paymentPending;
  }
}

/// Shopper-facing groups of [OrderStatus]. Empty [statuses] means every order.
enum OrderFilter {
  all('All', {}),
  pending('Pending', {OrderStatus.paymentPending}),
  active('Active', {
    OrderStatus.paid,
    OrderStatus.processing,
    OrderStatus.readyForPickup,
    OrderStatus.dispatched,
    OrderStatus.outForDelivery,
  }),
  delivered('Delivered', {OrderStatus.delivered}),
  closed('Closed', {OrderStatus.cancelled, OrderStatus.refunded}),

  /// Every order that was paid for, including those refunded later.
  receipts('Receipts', {
    OrderStatus.paid,
    OrderStatus.processing,
    OrderStatus.readyForPickup,
    OrderStatus.dispatched,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
    OrderStatus.refunded,
  });

  final String label;
  final Set<OrderStatus> statuses;

  const OrderFilter(this.label, this.statuses);

  bool matches(OrderSummary order) {
    if (this == OrderFilter.receipts && order.isCashDue) return false;
    return statuses.isEmpty || statuses.contains(order.status);
  }
}

String paymentMethodLabel(String raw) =>
    PaymentMethod.tryParse(raw)?.label ?? raw.replaceAll('_', ' ');

bool _isCash(String paymentMethod) =>
    paymentMethod == PaymentMethod.cashOnDelivery.apiValue;

bool _isCashDue(String paymentMethod, OrderStatus status) =>
    _isCash(paymentMethod) &&
    (status == OrderStatus.processing ||
        status == OrderStatus.readyForPickup ||
        status == OrderStatus.dispatched ||
        status == OrderStatus.outForDelivery);

class OrderStatusHistoryEntry {
  final String id;
  final String? fromStatus;
  final String toStatus;
  final String? changedBy;
  final String? note;
  final DateTime? changedAt;

  const OrderStatusHistoryEntry({
    required this.id,
    this.fromStatus,
    required this.toStatus,
    this.changedBy,
    this.note,
    this.changedAt,
  });

  factory OrderStatusHistoryEntry.fromJson(Map<String, dynamic> json) {
    return OrderStatusHistoryEntry(
      id: json['id']?.toString() ?? '',
      fromStatus: json['fromStatus']?.toString(),
      toStatus: json['toStatus']?.toString() ?? '',
      changedBy: json['changedBy']?.toString(),
      note: json['note'] as String?,
      changedAt: json['changedAt'] != null
          ? DateTime.tryParse(json['changedAt'].toString())
          : null,
    );
  }
}

class OrderSummary {
  final String orderId;
  final String orderNumber;
  final String? customerId;
  final OrderStatus status;
  final int itemCount;
  final double totalAmount;
  final String currency;
  final String paymentMethod;
  final String? estimatedShipDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderSummary({
    required this.orderId,
    required this.orderNumber,
    this.customerId,
    required this.status,
    required this.itemCount,
    required this.totalAmount,
    this.currency = 'USD',
    this.paymentMethod = 'BAKONG_KHQR',
    this.estimatedShipDate,
    this.createdAt,
    this.updatedAt,
  });

  bool get hasVisibleEstimatedShipDate =>
      status.isShipDateApplicable &&
      estimatedShipDate != null &&
      estimatedShipDate!.trim().isNotEmpty;

  bool get isCashOnDelivery => _isCash(paymentMethod);

  /// The courier still has to collect the money.
  bool get isCashDue => _isCashDue(paymentMethod, status);

  OrderSummary copyWith({
    OrderStatus? status,
    String? estimatedShipDate,
    bool clearEstimatedShipDate = false,
    DateTime? updatedAt,
  }) {
    return OrderSummary(
      orderId: orderId,
      orderNumber: orderNumber,
      customerId: customerId,
      status: status ?? this.status,
      itemCount: itemCount,
      totalAmount: totalAmount,
      currency: currency,
      paymentMethod: paymentMethod,
      estimatedShipDate: clearEstimatedShipDate
          ? null
          : (estimatedShipDate ?? this.estimatedShipDate),
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    return OrderSummary(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber'] as String? ?? '',
      customerId: json['customerId']?.toString(),
      status: OrderStatus.fromApiValue(json['status']?.toString()),
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      currency: json['currency'] as String? ?? 'USD',
      paymentMethod: json['paymentMethod'] as String? ?? 'BAKONG_KHQR',
      estimatedShipDate: json['estimatedShipDate']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

class OrderDetail {
  final String orderId;
  final String orderNumber;
  final String? customerId;
  final String? courierId;
  final OrderStatus status;
  final String paymentMethod;
  final String currency;
  final double? exchangeRate;
  final DateTime? paymentExpiresAt;
  final String? paymentTransactionId;
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double totalAmount;
  final ShippingAddressSnapshot? shippingAddress;
  final List<CheckoutItemSnapshot> items;
  final List<OrderStatusHistoryEntry> statusHistory;
  final String? notes;
  final String? estimatedShipDate;
  final int? refundWindowDays;
  final DateTime? refundEligibleUntil;
  final DateTime? dispatchedAt;
  final DateTime? deliveredAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderDetail({
    required this.orderId,
    required this.orderNumber,
    this.customerId,
    this.courierId,
    required this.status,
    this.paymentMethod = 'BAKONG_KHQR',
    this.currency = 'USD',
    this.exchangeRate,
    this.paymentExpiresAt,
    this.paymentTransactionId,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.totalAmount,
    this.shippingAddress,
    this.items = const [],
    this.statusHistory = const [],
    this.notes,
    this.estimatedShipDate,
    this.refundWindowDays,
    this.refundEligibleUntil,
    this.dispatchedAt,
    this.deliveredAt,
    this.createdAt,
    this.updatedAt,
  });

  bool get hasVisibleEstimatedShipDate =>
      status.isShipDateApplicable &&
      estimatedShipDate != null &&
      estimatedShipDate!.trim().isNotEmpty;

  bool get isCashOnDelivery => _isCash(paymentMethod);

  /// The courier still has to collect the money.
  bool get isCashDue => _isCashDue(paymentMethod, status);

  /// The shop has the money, or had it before a refund.
  bool get hasReceipt =>
      OrderFilter.receipts.statuses.contains(status) && !isCashDue;

  DateTime? get paidAt => isCashOnDelivery
      ? deliveredAt
      : statusHistory
            .where((entry) => entry.toStatus == OrderStatus.paid.apiValue)
            .firstOrNull
            ?.changedAt;

  /// A cash order is only paid once it is delivered.
  bool get isRefundableStatus => isCashOnDelivery
      ? status == OrderStatus.delivered
      : status.isRefundEligibleStatus;

  bool canPayNow({DateTime? now}) {
    if (status != OrderStatus.paymentPending) return false;
    final expiresAt = paymentExpiresAt;
    if (expiresAt == null) return true;
    return expiresAt.isAfter(now ?? DateTime.now());
  }

  bool get canCancel =>
      status == OrderStatus.paymentPending ||
      (isCashOnDelivery && status == OrderStatus.processing);

  bool isRefundWindowExpired({DateTime? now}) {
    final until = refundEligibleUntil;
    if (until == null) return false;
    return (now ?? DateTime.now()).isAfter(until);
  }

  bool isRefundEligible({DateTime? now}) {
    return isRefundableStatus && !isRefundWindowExpired(now: now);
  }

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    final rawHistory = json['statusHistory'] as List? ?? const [];
    final rawAddress = json['shippingAddress'];

    return OrderDetail(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber'] as String? ?? '',
      customerId: json['customerId']?.toString(),
      courierId: json['courierId']?.toString(),
      status: OrderStatus.fromApiValue(json['status']?.toString()),
      paymentMethod: json['paymentMethod'] as String? ?? 'BAKONG_KHQR',
      currency: json['currency'] as String? ?? 'USD',
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble(),
      paymentExpiresAt: json['paymentExpiresAt'] != null
          ? DateTime.tryParse(json['paymentExpiresAt'].toString())
          : null,
      paymentTransactionId: json['paymentTransactionId']?.toString(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      shippingAddress: rawAddress is Map
          ? ShippingAddressSnapshot.fromJson(
              Map<String, dynamic>.from(rawAddress),
            )
          : null,
      items: rawItems
          .whereType<Map>()
          .map(
            (i) => CheckoutItemSnapshot.fromJson(Map<String, dynamic>.from(i)),
          )
          .toList(),
      statusHistory: rawHistory
          .whereType<Map>()
          .map(
            (h) =>
                OrderStatusHistoryEntry.fromJson(Map<String, dynamic>.from(h)),
          )
          .toList(),
      notes: json['notes'] as String?,
      estimatedShipDate: json['estimatedShipDate']?.toString(),
      refundWindowDays: (json['refundWindowDays'] as num?)?.toInt(),
      refundEligibleUntil: json['refundEligibleUntil'] != null
          ? DateTime.tryParse(json['refundEligibleUntil'].toString())
          : null,
      dispatchedAt: json['dispatchedAt'] != null
          ? DateTime.tryParse(json['dispatchedAt'].toString())
          : null,
      deliveredAt: json['deliveredAt'] != null
          ? DateTime.tryParse(json['deliveredAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  factory OrderDetail.fromCheckoutOrder(CheckoutOrder order) {
    return OrderDetail(
      orderId: order.orderId,
      orderNumber: order.orderNumber,
      status: OrderStatus.fromApiValue(order.status),
      paymentMethod: order.paymentMethod,
      currency: order.currency,
      exchangeRate: order.exchangeRate,
      paymentExpiresAt: order.paymentExpiresAt,
      subtotal: order.subtotal,
      shippingFee: order.shippingFee,
      discountAmount: order.discountAmount,
      totalAmount: order.totalAmount,
      shippingAddress: order.shippingAddress,
      items: order.items,
      notes: order.notes,
      estimatedShipDate: order.estimatedShipDate,
      refundWindowDays: order.refundWindowDays,
      createdAt: order.createdAt,
    );
  }

  CheckoutOrder toCheckoutOrder() {
    return CheckoutOrder(
      orderId: orderId,
      orderNumber: orderNumber,
      status: status.apiValue,
      paymentMethod: paymentMethod,
      paymentExpiresAt: paymentExpiresAt,
      currency: currency,
      exchangeRate: exchangeRate,
      subtotal: subtotal,
      shippingFee: shippingFee,
      discountAmount: discountAmount,
      totalAmount: totalAmount,
      shippingAddress: shippingAddress,
      items: items,
      notes: notes,
      estimatedShipDate: hasVisibleEstimatedShipDate ? estimatedShipDate : null,
      refundWindowDays: refundWindowDays,
      createdAt: createdAt,
    );
  }
}
