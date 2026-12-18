class ProductColor {
  final String name;
  final String hex;

  ProductColor({required this.name, required this.hex});

  factory ProductColor.fromJson(Map<String, dynamic> json) {
    return ProductColor(
      name: json['name'] as String? ?? json['colorName'] as String? ?? '',
      hex: json['hex'] as String? ?? json['colorHex'] as String? ?? '#000000',
    );
  }
}

class ProductImage {
  final String id;
  final String imageUrl;
  final int displayOrder;

  const ProductImage({
    required this.id,
    required this.imageUrl,
    this.displayOrder = 0,
  });

  factory ProductImage.fromJson(Map<String, dynamic> json) {
    return ProductImage(
      id: json['id']?.toString() ?? '',
      imageUrl: json['imageUrl'] as String? ?? '',
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProductVariant {
  final String id;
  final String sku;
  final String colorName;
  final String colorHex;
  final String size;
  final int stockQuantity;
  final double? priceOverride;

  const ProductVariant({
    required this.id,
    required this.sku,
    required this.colorName,
    required this.colorHex,
    required this.size,
    required this.stockQuantity,
    this.priceOverride,
  });

  bool get inStock => stockQuantity > 0;

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      id: json['id']?.toString() ?? '',
      sku: json['sku'] as String? ?? '',
      colorName: json['colorName'] as String? ?? '',
      colorHex: json['colorHex'] as String? ?? '#000000',
      size: json['size'] as String? ?? '',
      stockQuantity: (json['stockQuantity'] as num?)?.toInt() ?? 0,
      priceOverride: (json['priceOverride'] as num?)?.toDouble(),
    );
  }
}

class Product {
  final int id;
  final String? uuidId;
  final String title;
  final String brand;
  final String category;
  final String subcategory;
  final String? subcategoryId;
  final String? subcategoryName;
  final double price;
  final double originalPrice;
  final int discountPercent;
  final double rating;
  final int reviewCount;
  final double? userRating;
  final bool isNew;
  final bool isFeatured;
  final String description;
  final String material;
  final String care;
  final List<ProductColor> colors;
  final List<String> sizes;
  final List<String> images;
  final List<ProductImage> productImages;
  final List<ProductVariant> variants;

  Product({
    required this.id,
    this.uuidId,
    required this.title,
    required this.brand,
    required this.category,
    required this.subcategory,
    this.subcategoryId,
    this.subcategoryName,
    required this.price,
    required this.originalPrice,
    required this.discountPercent,
    required this.rating,
    required this.reviewCount,
    this.userRating,
    required this.isNew,
    required this.isFeatured,
    required this.description,
    required this.material,
    required this.care,
    required this.colors,
    required this.sizes,
    required this.images,
    this.productImages = const [],
    this.variants = const [],
  });

  bool get hasVariants => variants.isNotEmpty;

  bool get isAnyVariantInStock =>
      variants.isEmpty || variants.any((v) => v.stockQuantity > 0);

  ProductVariant? findVariant({required String colorName, required String size}) {
    if (variants.isEmpty) return null;
    for (final v in variants) {
      final matchesColor =
          colorName.isEmpty ||
          v.colorName.toLowerCase() == colorName.toLowerCase();
      final matchesSize =
          size.isEmpty || v.size.toLowerCase() == size.toLowerCase();
      if (matchesColor && matchesSize) {
        return v;
      }
    }
    for (final v in variants) {
      if (v.size.toLowerCase() == size.toLowerCase()) return v;
    }
    return variants.first;
  }

  double effectivePriceFor(ProductVariant? variant) {
    return variant?.priceOverride ?? price;
  }

  int stockFor({required String colorName, required String size}) {
    final variant = findVariant(colorName: colorName, size: size);
    return variant?.stockQuantity ?? 99;
  }

  Product copyWith({
    int? id,
    String? uuidId,
    String? title,
    String? brand,
    String? category,
    String? subcategory,
    String? subcategoryId,
    String? subcategoryName,
    double? price,
    double? originalPrice,
    int? discountPercent,
    double? rating,
    int? reviewCount,
    double? userRating,
    bool? isNew,
    bool? isFeatured,
    String? description,
    String? material,
    String? care,
    List<ProductColor>? colors,
    List<String>? sizes,
    List<String>? images,
    List<ProductImage>? productImages,
    List<ProductVariant>? variants,
  }) {
    return Product(
      id: id ?? this.id,
      uuidId: uuidId ?? this.uuidId,
      title: title ?? this.title,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      subcategory: subcategory ?? this.subcategory,
      subcategoryId: subcategoryId ?? this.subcategoryId,
      subcategoryName: subcategoryName ?? this.subcategoryName,
      price: price ?? this.price,
      originalPrice: originalPrice ?? this.originalPrice,
      discountPercent: discountPercent ?? this.discountPercent,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      userRating: userRating ?? this.userRating,
      isNew: isNew ?? this.isNew,
      isFeatured: isFeatured ?? this.isFeatured,
      description: description ?? this.description,
      material: material ?? this.material,
      care: care ?? this.care,
      colors: colors ?? this.colors,
      sizes: sizes ?? this.sizes,
      images: images ?? this.images,
      productImages: productImages ?? this.productImages,
      variants: variants ?? this.variants,
    );
  }

  factory Product.fromApiJson(Map<String, dynamic> json) =>
      Product.fromJson(json);

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawColors = json['colors'] as List? ?? const [];
    final rawSizes = json['sizes'] as List? ?? const [];
    final rawImages = json['images'] as List? ?? const [];
    final rawVariants = json['variants'] as List? ?? const [];

    final parsedVariants = rawVariants
        .whereType<Map>()
        .map((v) => ProductVariant.fromJson(Map<String, dynamic>.from(v)))
        .toList();

    final parsedProductImages = rawImages
        .whereType<Map>()
        .map((i) => ProductImage.fromJson(Map<String, dynamic>.from(i)))
        .toList()
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    final imageUrls = parsedProductImages.isNotEmpty
        ? parsedProductImages
              .map((i) => i.imageUrl)
              .where((u) => u.isNotEmpty)
              .toList()
        : rawImages.map((i) => i.toString()).where((u) => u.isNotEmpty).toList();

    final parsedColors = rawColors
        .whereType<Map>()
        .map((c) => ProductColor.fromJson(Map<String, dynamic>.from(c)))
        .toList();

    if (parsedColors.isEmpty && parsedVariants.isNotEmpty) {
      final seen = <String>{};
      for (final v in parsedVariants) {
        if (v.colorName.isNotEmpty && seen.add(v.colorName.toLowerCase())) {
          parsedColors.add(
            ProductColor(
              name: v.colorName,
              hex: v.colorHex.isNotEmpty ? v.colorHex : '#000000',
            ),
          );
        }
      }
    }

    final parsedSizes = rawSizes.isNotEmpty
        ? rawSizes.map((s) => s.toString()).toList()
        : parsedVariants
              .map((v) => v.size)
              .where((s) => s.isNotEmpty)
              .toSet()
              .toList();

    final subMap = json['subcategory'] is Map
        ? Map<String, dynamic>.from(json['subcategory'] as Map)
        : null;

    final resolvedPrice =
        (json['basePrice'] as num?)?.toDouble() ??
        (json['price'] as num?)?.toDouble() ??
        0.0;
    final resolvedOriginalPrice =
        (json['originalPrice'] as num?)?.toDouble() ?? resolvedPrice;

    return Product(
      id: json['id'] is num
          ? (json['id'] as num).toInt()
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      uuidId: json['uuidId']?.toString(),
      title: json['title'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      category: json['category'] as String? ?? '',
      subcategory: subMap != null
          ? (subMap['slug'] as String? ?? subMap['name'] as String? ?? '')
          : (json['subcategory'] as String? ?? ''),
      subcategoryId: subMap?['id']?.toString(),
      subcategoryName: subMap?['name'] as String?,
      price: resolvedPrice,
      originalPrice: resolvedOriginalPrice,
      discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      userRating: (json['userRating'] as num?)?.toDouble(),
      isNew: json['isNew'] as bool? ?? false,
      isFeatured: json['isFeatured'] as bool? ?? false,
      description: json['description'] as String? ?? '',
      material: json['material'] as String? ?? '',
      care: json['care'] as String? ?? '',
      colors: parsedColors,
      sizes: parsedSizes,
      images: imageUrls,
      productImages: parsedProductImages,
      variants: parsedVariants,
    );
  }
}

class FeatureProduct {
  final String exclusiveOffersTitle;
  final String bestSellingsTitle;
  final String featuresTitle;
  final List<Product> exclusiveOffers;
  final List<Product> bestSellings;
  final List<Product> features;

  const FeatureProduct({
    this.exclusiveOffersTitle = 'EXCLUSIVE OFFERS',
    this.bestSellingsTitle = 'BEST SELLING',
    this.featuresTitle = 'EXPLORE CATEGORIES',
    this.exclusiveOffers = const [],
    this.bestSellings = const [],
    this.features = const [],
  });

  String get newArrivalsTitle => exclusiveOffersTitle;
  String get trendingTitle => bestSellingsTitle;
  String get categoriesTitle => featuresTitle;

  factory FeatureProduct.fromJson(Map<String, dynamic> json) {
    return FeatureProduct(
      exclusiveOffersTitle:
          json['exclusive_offers_title'] as String? ??
          json['new_arrivals_title'] as String? ??
          'EXCLUSIVE OFFERS',
      bestSellingsTitle:
          json['best_sellings_title'] as String? ??
          json['trending_title'] as String? ??
          'BEST SELLING',
      featuresTitle:
          json['features_title'] as String? ??
          json['categories_title'] as String? ??
          'EXPLORE CATEGORIES',
      exclusiveOffers: (json['exclusive_offers'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => Product.fromJson(e))
          .toList(),
      bestSellings: (json['best_sellings'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => Product.fromJson(e))
          .toList(),
      features: (json['features'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((e) => Product.fromJson(e))
          .toList(),
    );
  }
}
