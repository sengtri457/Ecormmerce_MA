import 'payment_method.dart';
import 'product.dart';

class CheckoutItemSnapshot {
  final String variantId;
  final int productId;
  final String sku;
  final String title;
  final String brand;
  final String colorName;
  final String size;
  final String? imageUrl;
  final double unitPrice;
  final int quantity;
  final double lineTotal;

  const CheckoutItemSnapshot({
    required this.variantId,
    required this.productId,
    required this.sku,
    required this.title,
    required this.brand,
    required this.colorName,
    required this.size,
    this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.lineTotal,
  });

  /// Enough of the product to open its page, which loads the rest.
  Product toProduct() => Product(
    id: productId,
    title: title,
    brand: brand,
    category: '',
    subcategory: '',
    price: unitPrice,
    originalPrice: unitPrice,
    discountPercent: 0,
    rating: 0,
    reviewCount: 0,
    isNew: false,
    isFeatured: false,
    description: '',
    material: '',
    care: '',
    colors: const [],
    sizes: const [],
    images: [if (imageUrl?.isNotEmpty ?? false) imageUrl!],
  );

  factory CheckoutItemSnapshot.fromJson(Map<String, dynamic> json) {
    final price = (json['unitPrice'] as num?)?.toDouble() ?? 0.0;
    final qty = (json['quantity'] as num?)?.toInt() ?? 1;
    return CheckoutItemSnapshot(
      variantId: json['variantId']?.toString() ?? '',
      productId: json['productId'] is num
          ? (json['productId'] as num).toInt()
          : int.tryParse(json['productId']?.toString() ?? '0') ?? 0,
      sku: json['sku'] as String? ?? '',
      title: json['title'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      colorName: json['colorName'] as String? ?? '',
      size: json['size'] as String? ?? '',
      imageUrl: json['imageUrl'] as String?,
      unitPrice: price,
      quantity: qty,
      lineTotal: (json['lineTotal'] as num?)?.toDouble() ?? (price * qty),
    );
  }
}

class ShippingAddressSnapshot {
  final String? shippingAddressId;
  final String recipientName;
  final String recipientPhone;
  final String street;
  final String city;
  final String country;

  const ShippingAddressSnapshot({
    this.shippingAddressId,
    required this.recipientName,
    required this.recipientPhone,
    required this.street,
    required this.city,
    required this.country,
  });

  String get formattedAddress {
    return [street.trim(), city.trim(), country.trim()]
        .where((s) => s.isNotEmpty)
        .join(', ');
  }

  factory ShippingAddressSnapshot.fromJson(Map<String, dynamic> json) {
    return ShippingAddressSnapshot(
      shippingAddressId: json['shippingAddressId']?.toString(),
      recipientName: json['recipientName'] as String? ?? '',
      recipientPhone:
          (json['recipientPhone'] as String?) ??
          (json['phone'] as String?) ??
          '',
      street: json['street'] as String? ?? '',
      city: json['city'] as String? ?? '',
      country: json['country'] as String? ?? '',
    );
  }
}

class CheckoutPreview {
  final List<CheckoutItemSnapshot> items;
  final ShippingAddressSnapshot? shippingAddress;
  final int totalQuantity;
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double totalAmount;
  final String? appliedPromoCode;
  final String currency;
  final double? exchangeRate;
  final String paymentMethod;
  final List<PaymentMethodOption> availablePaymentMethods;
  final String? estimatedShipDate;
  final int? refundWindowDays;

  const CheckoutPreview({
    required this.items,
    this.shippingAddress,
    required this.totalQuantity,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.totalAmount,
    this.appliedPromoCode,
    this.currency = 'USD',
    this.exchangeRate,
    this.paymentMethod = 'BAKONG_KHQR',
    this.availablePaymentMethods = const [],
    this.estimatedShipDate,
    this.refundWindowDays,
  });

  factory CheckoutPreview.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    final parsedItems = rawItems
        .whereType<Map>()
        .map(
          (i) => CheckoutItemSnapshot.fromJson(Map<String, dynamic>.from(i)),
        )
        .toList();
    final rawAddress = json['shippingAddress'];

    return CheckoutPreview(
      items: parsedItems,
      shippingAddress: rawAddress is Map
          ? ShippingAddressSnapshot.fromJson(
              Map<String, dynamic>.from(rawAddress),
            )
          : null,
      totalQuantity:
          (json['totalQuantity'] as num?)?.toInt() ??
          parsedItems.fold<int>(0, (sum, i) => sum + i.quantity),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      appliedPromoCode: json['appliedPromoCode'] as String?,
      currency: json['currency'] as String? ?? 'USD',
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble(),
      paymentMethod: json['paymentMethod'] as String? ?? 'BAKONG_KHQR',
      availablePaymentMethods: PaymentMethodOption.listFromJson(
        json['availablePaymentMethods'],
      ),
      estimatedShipDate: json['estimatedShipDate']?.toString(),
      refundWindowDays: (json['refundWindowDays'] as num?)?.toInt(),
    );
  }
}

class CheckoutOrder {
  final String orderId;
  final String orderNumber;
  final String status;
  final String paymentMethod;
  final DateTime? paymentExpiresAt;
  final String currency;
  final double? exchangeRate;
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double totalAmount;
  final String? appliedPromoCode;
  final ShippingAddressSnapshot? shippingAddress;
  final List<CheckoutItemSnapshot> items;
  final String? notes;
  final String? estimatedShipDate;
  final int? refundWindowDays;
  final DateTime? createdAt;

  const CheckoutOrder({
    required this.orderId,
    required this.orderNumber,
    required this.status,
    this.paymentMethod = 'BAKONG_KHQR',
    this.paymentExpiresAt,
    this.currency = 'USD',
    this.exchangeRate,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.totalAmount,
    this.appliedPromoCode,
    this.shippingAddress,
    this.items = const [],
    this.notes,
    this.estimatedShipDate,
    this.refundWindowDays,
    this.createdAt,
  });

  bool get isCashOnDelivery =>
      paymentMethod == PaymentMethod.cashOnDelivery.apiValue;

  factory CheckoutOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    final rawAddress = json['shippingAddress'];

    return CheckoutOrder(
      orderId: json['orderId']?.toString() ?? '',
      orderNumber: json['orderNumber'] as String? ?? '',
      status: json['status']?.toString() ?? '',
      paymentMethod: json['paymentMethod'] as String? ?? 'BAKONG_KHQR',
      paymentExpiresAt: json['paymentExpiresAt'] != null
          ? DateTime.tryParse(json['paymentExpiresAt'].toString())
          : null,
      currency: json['currency'] as String? ?? 'USD',
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      appliedPromoCode: json['appliedPromoCode'] as String?,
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
      notes: json['notes'] as String?,
      estimatedShipDate: json['estimatedShipDate']?.toString(),
      refundWindowDays: (json['refundWindowDays'] as num?)?.toInt(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }
}
