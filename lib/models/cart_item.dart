import 'product.dart';

class CartItem {
  final String id;
  final int productId;
  final String? productUuid;
  final String? variantId;
  final String? sku;
  final String title;
  final String brand;
  final double price;
  final double originalPrice;
  final double? _lineTotal;
  final String color;
  final String colorHex;
  final String size;
  int quantity;
  final int availableStock;
  final bool available;
  final String imageUrl;
  bool isSelected;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  CartItem({
    required this.id,
    required this.productId,
    this.productUuid,
    this.variantId,
    this.sku,
    required this.title,
    required this.brand,
    required this.price,
    required this.originalPrice,
    double? lineTotal,
    required this.color,
    this.colorHex = '#000000',
    required this.size,
    required this.quantity,
    this.availableStock = 99,
    this.available = true,
    required this.imageUrl,
    this.isSelected = true,
    this.createdAt,
    this.updatedAt,
  }) : _lineTotal = lineTotal;

  String get colorName => color;
  double get displayUnitPrice => price;
  double get lineTotal => _lineTotal ?? (price * quantity);
  bool get selected => isSelected;

  /// Enough to open the product page, which then loads the rest.
  Product toProduct() => Product(
    id: productId,
    uuidId: productUuid,
    title: title,
    brand: brand,
    category: '',
    subcategory: '',
    price: price,
    originalPrice: originalPrice,
    discountPercent: 0,
    rating: 0,
    reviewCount: 0,
    isNew: false,
    isFeatured: false,
    description: '',
    material: '',
    care: '',
    colors: [if (color.isNotEmpty) ProductColor(name: color, hex: colorHex)],
    sizes: [if (size.isNotEmpty) size],
    images: [if (imageUrl.isNotEmpty) imageUrl],
  );

  CartItem copyWith({
    String? id,
    int? productId,
    String? productUuid,
    String? variantId,
    String? sku,
    String? title,
    String? brand,
    double? price,
    double? originalPrice,
    double? lineTotal,
    String? color,
    String? colorHex,
    String? size,
    int? quantity,
    int? availableStock,
    bool? available,
    String? imageUrl,
    bool? isSelected,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final resolvedLineTotal =
        lineTotal ??
        ((price != null && price != this.price) ||
                (quantity != null && quantity != this.quantity)
            ? null
            : _lineTotal);
    return CartItem(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      productUuid: productUuid ?? this.productUuid,
      variantId: variantId ?? this.variantId,
      sku: sku ?? this.sku,
      title: title ?? this.title,
      brand: brand ?? this.brand,
      price: price ?? this.price,
      originalPrice: originalPrice ?? this.originalPrice,
      lineTotal: resolvedLineTotal,
      color: color ?? this.color,
      colorHex: colorHex ?? this.colorHex,
      size: size ?? this.size,
      quantity: quantity ?? this.quantity,
      availableStock: availableStock ?? this.availableStock,
      available: available ?? this.available,
      imageUrl: imageUrl ?? this.imageUrl,
      isSelected: isSelected ?? this.isSelected,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final unitPrice =
        (json['displayUnitPrice'] as num?)?.toDouble() ??
        (json['price'] as num?)?.toDouble() ??
        0.0;
    final resolvedOriginalPrice =
        (json['originalPrice'] as num?)?.toDouble() ?? unitPrice;

    return CartItem(
      id: json['id']?.toString() ?? '',
      productId: json['productId'] is num
          ? (json['productId'] as num).toInt()
          : int.tryParse(json['productId']?.toString() ?? '0') ?? 0,
      productUuid: json['productUuid']?.toString(),
      variantId: json['variantId']?.toString(),
      sku: json['sku']?.toString(),
      title: json['title'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      price: unitPrice,
      originalPrice: resolvedOriginalPrice,
      lineTotal: (json['lineTotal'] as num?)?.toDouble(),
      color: (json['colorName'] as String?) ?? (json['color'] as String?) ?? '',
      colorHex: (json['colorHex'] as String?) ?? '#000000',
      size: json['size'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      availableStock: (json['availableStock'] as num?)?.toInt() ?? 99,
      available: (json['available'] as bool?) ?? true,
      imageUrl: json['imageUrl'] as String? ?? '',
      isSelected:
          (json['selected'] as bool?) ?? (json['isSelected'] as bool?) ?? true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

class CartModel {
  final List<CartItem> items;
  final int totalLineItems;
  final int totalQuantity;
  final int selectedQuantity;
  final double estimatedSubtotal;
  final double estimatedShippingFee;
  final double freeShippingThreshold;
  final double estimatedTotal;
  final String currency;
  final String pricingNote;

  const CartModel({
    required this.items,
    required this.totalLineItems,
    required this.totalQuantity,
    required this.selectedQuantity,
    required this.estimatedSubtotal,
    required this.estimatedShippingFee,
    required this.freeShippingThreshold,
    required this.estimatedTotal,
    this.currency = 'USD',
    this.pricingNote = '',
  });

  const CartModel.empty()
    : items = const [],
      totalLineItems = 0,
      totalQuantity = 0,
      selectedQuantity = 0,
      estimatedSubtotal = 0.0,
      estimatedShippingFee = 0.0,
      freeShippingThreshold = 100.0,
      estimatedTotal = 0.0,
      currency = 'USD',
      pricingNote = '';

  bool get isEmpty => items.isEmpty;
  List<CartItem> get selectedItems => items.where((i) => i.isSelected).toList();
  bool get hasUnavailableSelectedItem =>
      items.any((i) => i.isSelected && !i.available);
  int get selectedLineItemCount => selectedItems.length;
  bool get isAllSelected =>
      items.isNotEmpty && items.every((i) => i.isSelected);

  CartModel copyWith({
    List<CartItem>? items,
    int? totalLineItems,
    int? totalQuantity,
    int? selectedQuantity,
    double? estimatedSubtotal,
    double? estimatedShippingFee,
    double? freeShippingThreshold,
    double? estimatedTotal,
    String? currency,
    String? pricingNote,
  }) {
    return CartModel(
      items: items ?? this.items,
      totalLineItems: totalLineItems ?? this.totalLineItems,
      totalQuantity: totalQuantity ?? this.totalQuantity,
      selectedQuantity: selectedQuantity ?? this.selectedQuantity,
      estimatedSubtotal: estimatedSubtotal ?? this.estimatedSubtotal,
      estimatedShippingFee: estimatedShippingFee ?? this.estimatedShippingFee,
      freeShippingThreshold:
          freeShippingThreshold ?? this.freeShippingThreshold,
      estimatedTotal: estimatedTotal ?? this.estimatedTotal,
      currency: currency ?? this.currency,
      pricingNote: pricingNote ?? this.pricingNote,
    );
  }

  factory CartModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? const [];
    final parsedItems = rawItems
        .whereType<Map>()
        .map((i) => CartItem.fromJson(Map<String, dynamic>.from(i)))
        .toList();

    final parsedTotalQty =
        (json['totalQuantity'] as num?)?.toInt() ??
        parsedItems.fold<int>(0, (sum, i) => sum + i.quantity);
    final parsedSelectedQty =
        (json['selectedQuantity'] as num?)?.toInt() ??
        parsedItems
            .where((i) => i.isSelected)
            .fold<int>(0, (sum, i) => sum + i.quantity);
    final parsedSubtotal =
        (json['estimatedSubtotal'] as num?)?.toDouble() ?? 0.0;
    final parsedShipping =
        (json['estimatedShippingFee'] as num?)?.toDouble() ?? 0.0;

    return CartModel(
      items: parsedItems,
      totalLineItems:
          (json['totalLineItems'] as num?)?.toInt() ?? parsedItems.length,
      totalQuantity: parsedTotalQty,
      selectedQuantity: parsedSelectedQty,
      estimatedSubtotal: parsedSubtotal,
      estimatedShippingFee: parsedShipping,
      freeShippingThreshold:
          (json['freeShippingThreshold'] as num?)?.toDouble() ?? 100.0,
      estimatedTotal:
          (json['estimatedTotal'] as num?)?.toDouble() ??
          (parsedSubtotal + parsedShipping),
      currency: json['currency'] as String? ?? 'USD',
      pricingNote: json['pricingNote'] as String? ?? '',
    );
  }
}

class ShippingAddress {
  final String name;
  final String street;
  final String city;
  final String country;
  final String phone;

  ShippingAddress({
    required this.name,
    required this.street,
    required this.city,
    required this.country,
    required this.phone,
  });

  factory ShippingAddress.fromJson(Map<String, dynamic> json) {
    return ShippingAddress(
      name: json['name'] as String? ?? '',
      street: json['street'] as String? ?? '',
      city: json['city'] as String? ?? '',
      country: json['country'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
    );
  }
}
