import 'product.dart';

class WishlistItem {
  final int productId;
  final String? productUuid;
  final String title;
  final String brand;
  final double basePrice;
  final double originalPrice;
  final int discountPercent;
  final double rating;
  final int reviewCount;
  final String? primaryImageUrl;
  final bool inStock;
  final List<ProductVariant> variants;
  final DateTime? addedAt;

  const WishlistItem({
    required this.productId,
    this.productUuid,
    required this.title,
    required this.brand,
    required this.basePrice,
    required this.originalPrice,
    this.discountPercent = 0,
    this.rating = 5.0,
    this.reviewCount = 0,
    this.primaryImageUrl,
    this.inStock = true,
    this.variants = const [],
    this.addedAt,
  });

  factory WishlistItem.fromJson(Map<String, dynamic> json) {
    final rawVariants = json['variants'] as List? ?? const [];
    final parsedVariants = rawVariants
        .whereType<Map>()
        .map((v) => ProductVariant.fromJson(Map<String, dynamic>.from(v)))
        .toList();

    final resolvedBasePrice =
        (json['basePrice'] as num?)?.toDouble() ??
        (json['price'] as num?)?.toDouble() ??
        0.0;
    final resolvedOriginalPrice =
        (json['originalPrice'] as num?)?.toDouble() ?? resolvedBasePrice;

    final rawAddedAt = json['addedAt'];

    return WishlistItem(
      productId: json['productId'] is num
          ? (json['productId'] as num).toInt()
          : int.tryParse(json['productId']?.toString() ?? '0') ?? 0,
      productUuid: json['productUuid']?.toString(),
      title: json['title'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      basePrice: resolvedBasePrice,
      originalPrice: resolvedOriginalPrice,
      discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      primaryImageUrl: json['primaryImageUrl'] as String?,
      inStock:
          (json['inStock'] as bool?) ?? parsedVariants.any((v) => v.inStock),
      variants: parsedVariants,
      addedAt: rawAddedAt != null
          ? DateTime.tryParse(rawAddedAt.toString())
          : null,
    );
  }

  factory WishlistItem.fromProduct(Product product) {
    return WishlistItem(
      productId: product.id,
      productUuid: product.uuidId,
      title: product.title,
      brand: product.brand,
      basePrice: product.price,
      originalPrice: product.originalPrice,
      discountPercent: product.discountPercent,
      rating: product.rating,
      reviewCount: product.reviewCount,
      primaryImageUrl: product.images.isNotEmpty ? product.images.first : null,
      inStock: product.isAnyVariantInStock,
      variants: product.variants,
      addedAt: DateTime.now(),
    );
  }

  List<String> get availableSizes {
    final seen = <String>{};
    for (final v in variants) {
      if (v.size.isNotEmpty) {
        seen.add(v.size);
      }
    }
    return seen.toList();
  }

  List<ProductColor> get availableColors {
    final seen = <String>{};
    final colors = <ProductColor>[];
    for (final v in variants) {
      if (v.colorName.isNotEmpty && seen.add(v.colorName.toLowerCase())) {
        colors.add(
          ProductColor(
            name: v.colorName,
            hex: v.colorHex.isNotEmpty ? v.colorHex : '#000000',
          ),
        );
      }
    }
    return colors;
  }

  /// True when the shopper has to say which one they want.
  bool get hasOptions =>
      availableSizes.length > 1 || availableColors.length > 1;

  double effectivePriceFor(ProductVariant? variant) {
    return variant?.priceOverride ?? basePrice;
  }

  ProductVariant? resolveVariant({String? size, String? colorName}) {
    if (variants.isEmpty) return null;

    final normalizedSize = size?.trim().toLowerCase() ?? '';
    final normalizedColor = colorName?.trim().toLowerCase() ?? '';

    if (normalizedSize.isNotEmpty && normalizedColor.isNotEmpty) {
      final bothMatches = variants.where(
        (v) =>
            v.size.toLowerCase() == normalizedSize &&
            v.colorName.toLowerCase() == normalizedColor,
      );
      if (bothMatches.isNotEmpty) {
        return bothMatches.firstWhere(
          (v) => v.inStock,
          orElse: () => bothMatches.first,
        );
      }
    }

    if (normalizedSize.isNotEmpty) {
      final sizeMatches = variants.where(
        (v) => v.size.toLowerCase() == normalizedSize,
      );
      if (sizeMatches.isNotEmpty) {
        return sizeMatches.firstWhere(
          (v) => v.inStock,
          orElse: () => sizeMatches.first,
        );
      }
    }

    if (normalizedColor.isNotEmpty) {
      final colorMatches = variants.where(
        (v) => v.colorName.toLowerCase() == normalizedColor,
      );
      if (colorMatches.isNotEmpty) {
        return colorMatches.firstWhere(
          (v) => v.inStock,
          orElse: () => colorMatches.first,
        );
      }
    }

    return variants.firstWhere((v) => v.inStock, orElse: () => variants.first);
  }

  Product toProduct() {
    return Product(
      id: productId,
      uuidId: productUuid,
      title: title,
      brand: brand,
      category: '',
      subcategory: '',
      price: basePrice,
      originalPrice: originalPrice,
      discountPercent: discountPercent,
      rating: rating,
      reviewCount: reviewCount,
      isNew: false,
      isFeatured: false,
      description: '',
      material: '',
      care: '',
      colors: availableColors,
      sizes: availableSizes,
      images: [
        if (primaryImageUrl != null && primaryImageUrl!.isNotEmpty)
          primaryImageUrl!,
      ],
      variants: variants,
    );
  }
}

class WishlistCheckResult {
  final int productId;
  final bool inWishlist;

  const WishlistCheckResult({
    required this.productId,
    required this.inWishlist,
  });

  factory WishlistCheckResult.fromJson(Map<String, dynamic> json) {
    return WishlistCheckResult(
      productId: json['productId'] is num
          ? (json['productId'] as num).toInt()
          : int.tryParse(json['productId']?.toString() ?? '0') ?? 0,
      inWishlist: json['inWishlist'] as bool? ?? false,
    );
  }
}
