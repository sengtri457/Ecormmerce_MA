import 'payment_method.dart';
import 'product.dart';

class StoreBanner {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String linkType;
  final String linkTarget;
  final int displayOrder;
  final bool isActive;
  final DateTime? startsAt;
  final DateTime? expiresAt;

  const StoreBanner({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.imageUrl,
    this.linkType = '',
    this.linkTarget = '',
    this.displayOrder = 0,
    this.isActive = true,
    this.startsAt,
    this.expiresAt,
  });

  factory StoreBanner.fromJson(Map<String, dynamic> json) {
    return StoreBanner(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      linkType: json['linkType'] as String? ?? '',
      linkTarget: json['linkTarget'] as String? ?? '',
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      // Jackson serializes primitive `boolean isActive` as "active" in BannerResponse.
      isActive: (json['isActive'] ?? json['active']) as bool? ?? true,
      startsAt: json['startsAt'] != null
          ? DateTime.tryParse(json['startsAt'].toString())
          : null,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
    );
  }
}

class PublicStoreSettings {
  final String storeName;
  final String supportEmail;
  final String supportPhone;
  final String currency;
  final double exchangeRateKhr;
  final double standardShippingFee;
  final double freeShippingThreshold;
  final int estimatedShipBusinessDays;
  final int refundWindowDays;
  final String refundPolicySummary;
  final List<PaymentMethodOption> availablePaymentMethods;

  const PublicStoreSettings({
    this.storeName = 'ClothesDev',
    this.supportEmail = 'concierge@ma-atelier.com',
    this.supportPhone = '+855 23 900 100',
    this.currency = 'USD',
    this.exchangeRateKhr = 4100.0,
    this.standardShippingFee = 2.50,
    this.freeShippingThreshold = 100.0,
    this.estimatedShipBusinessDays = 2,
    this.refundWindowDays = 7,
    this.refundPolicySummary =
        'Orders are eligible for a refund request within 7 days of payment confirmation.',
    this.availablePaymentMethods = const [],
  });

  bool get offersCash => availablePaymentMethods.any(
    (option) =>
        option.enabled && option.method == PaymentMethod.cashOnDelivery,
  );

  factory PublicStoreSettings.fromJson(Map<String, dynamic> json) {
    return PublicStoreSettings(
      storeName: json['storeName'] as String? ?? 'ClothesDev',
      supportEmail:
          json['supportEmail'] as String? ?? 'concierge@ma-atelier.com',
      supportPhone: json['supportPhone'] as String? ?? '+855 23 900 100',
      currency: json['currency'] as String? ?? 'USD',
      exchangeRateKhr: (json['exchangeRateKhr'] as num?)?.toDouble() ?? 4100.0,
      standardShippingFee:
          (json['standardShippingFee'] as num?)?.toDouble() ?? 2.50,
      freeShippingThreshold:
          (json['freeShippingThreshold'] as num?)?.toDouble() ?? 100.0,
      estimatedShipBusinessDays:
          (json['estimatedShipBusinessDays'] as num?)?.toInt() ?? 2,
      refundWindowDays: (json['refundWindowDays'] as num?)?.toInt() ?? 7,
      refundPolicySummary:
          json['refundPolicySummary'] as String? ??
          'Orders are eligible for a refund request within 7 days of payment confirmation.',
      availablePaymentMethods: PaymentMethodOption.listFromJson(
        json['availablePaymentMethods'],
      ),
    );
  }
}

class HomePageProducts {
  final List<Product> exclusiveProducts;
  final List<Product> bestSellingProducts;

  const HomePageProducts({
    this.exclusiveProducts = const [],
    this.bestSellingProducts = const [],
  });

  factory HomePageProducts.fromJson(Map<String, dynamic> json) {
    final exclusiveRaw = json['exclusiveProducts'] as List? ?? const [];
    final bestRaw = json['bestSellingProducts'] as List? ?? const [];
    return HomePageProducts(
      exclusiveProducts: exclusiveRaw
          .whereType<Map>()
          .map((e) => Product.fromApiJson(Map<String, dynamic>.from(e)))
          .toList(),
      bestSellingProducts: bestRaw
          .whereType<Map>()
          .map((e) => Product.fromApiJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class DepartmentProducts {
  final List<Product> newProducts;
  final List<Product> trendingProducts;

  const DepartmentProducts({
    this.newProducts = const [],
    this.trendingProducts = const [],
  });

  factory DepartmentProducts.fromJson(Map<String, dynamic> json) {
    final newRaw = json['newProducts'] as List? ?? const [];
    final trendingRaw = json['trendingProducts'] as List? ?? const [];
    return DepartmentProducts(
      newProducts: newRaw
          .whereType<Map>()
          .map((e) => Product.fromApiJson(Map<String, dynamic>.from(e)))
          .toList(),
      trendingProducts: trendingRaw
          .whereType<Map>()
          .map((e) => Product.fromApiJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
