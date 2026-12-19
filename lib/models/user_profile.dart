class UserAddress {
  final String id;
  final String label;
  final String recipientName;
  final String phone;
  final bool isDefault;
  final String street;
  final String city;
  final String country;
  final String? postalCode;
  final double? latitude;
  final double? longitude;
  final DateTime? createdAt;

  UserAddress({
    required this.id,
    required this.label,
    this.recipientName = '',
    this.phone = '',
    required this.isDefault,
    required this.street,
    required this.city,
    required this.country,
    this.postalCode,
    this.latitude,
    this.longitude,
    this.createdAt,
  });

  UserAddress copyWith({
    String? id,
    String? label,
    String? recipientName,
    String? phone,
    bool? isDefault,
    String? street,
    String? city,
    String? country,
    String? postalCode,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
  }) {
    return UserAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      recipientName: recipientName ?? this.recipientName,
      phone: phone ?? this.phone,
      isDefault: isDefault ?? this.isDefault,
      street: street ?? this.street,
      city: city ?? this.city,
      country: country ?? this.country,
      postalCode: postalCode ?? this.postalCode,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory UserAddress.fromJson(Map<String, dynamic> json) {
    return UserAddress(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      recipientName: json['recipientName'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      // Jackson serializes primitive `boolean isDefault` as "default" in AddressResponse.
      isDefault: (json['isDefault'] ?? json['default']) as bool? ?? false,
      street: json['street'] as String? ?? '',
      city: json['city'] as String? ?? '',
      country: json['country'] as String? ?? '',
      postalCode: json['postalCode'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toRequestJson() {
    return {
      'label': label.trim(),
      'recipientName': recipientName.trim(),
      'phone': phone.trim(),
      'street': street.trim(),
      'city': city.trim(),
      'country': country.trim(),
      if (postalCode != null && postalCode!.trim().isNotEmpty)
        'postalCode': postalCode!.trim(),
      'isDefault': isDefault,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    };
  }

  Map<String, dynamic> toJson() => toRequestJson();

  String get formattedAddress {
    final parts = <String>[
      street.trim(),
      city.trim(),
      if (postalCode != null && postalCode!.trim().isNotEmpty)
        postalCode!.trim(),
      country.trim(),
    ].where((s) => s.isNotEmpty).toList();
    return parts.join(', ');
  }
}

class UserPaymentMethod {
  final String id;
  final String brand;
  final String last4;
  final bool isDefault;
  final String expiry;

  UserPaymentMethod({
    required this.id,
    required this.brand,
    required this.last4,
    required this.isDefault,
    required this.expiry,
  });

  factory UserPaymentMethod.fromJson(Map<String, dynamic> json) {
    return UserPaymentMethod(
      id: json['id'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      last4: json['last4'] as String? ?? '',
      isDefault: (json['isDefault'] ?? json['default']) as bool? ?? false,
      expiry: json['expiry'] as String? ?? '',
    );
  }
}

class UserProfile {
  final String id;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String avatarUrl;
  final String tier;
  final String role;
  final bool active;
  final int ordersCount;
  final int wishlistCount;
  final int addressesCount;
  final List<UserAddress> addresses;
  final List<UserPaymentMethod> paymentMethods;

  UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phoneNumber = '',
    required this.avatarUrl,
    required this.tier,
    this.role = 'ROLE_CUSTOMER',
    this.active = true,
    required this.ordersCount,
    required this.wishlistCount,
    int? addressesCount,
    this.addresses = const [],
    this.paymentMethods = const [],
  }) : addressesCount = addressesCount ?? addresses.length;

  UserProfile copyWith({
    String? id,
    String? fullName,
    String? email,
    String? phoneNumber,
    String? avatarUrl,
    String? tier,
    String? role,
    bool? active,
    int? ordersCount,
    int? wishlistCount,
    int? addressesCount,
    List<UserAddress>? addresses,
    List<UserPaymentMethod>? paymentMethods,
  }) {
    return UserProfile(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      tier: tier ?? this.tier,
      role: role ?? this.role,
      active: active ?? this.active,
      ordersCount: ordersCount ?? this.ordersCount,
      wishlistCount: wishlistCount ?? this.wishlistCount,
      addressesCount: addressesCount ?? this.addressesCount,
      addresses: addresses ?? this.addresses,
      paymentMethods: paymentMethods ?? this.paymentMethods,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final rawAddresses = json['addresses'] as List? ?? const [];
    final rawPayments = json['paymentMethods'] as List? ?? const [];
    final parsedAddresses = rawAddresses
        .whereType<Map<String, dynamic>>()
        .map((a) => UserAddress.fromJson(a))
        .toList();

    return UserProfile(
      id: json['id'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String? ?? '',
      tier: json['tier'] as String? ?? 'Member',
      role: json['role'] as String? ?? 'ROLE_CUSTOMER',
      active: json['active'] as bool? ?? true,
      ordersCount: (json['ordersCount'] as num?)?.toInt() ?? 0,
      wishlistCount: (json['wishlistCount'] as num?)?.toInt() ?? 0,
      addressesCount:
          (json['addressesCount'] as num?)?.toInt() ?? parsedAddresses.length,
      addresses: parsedAddresses,
      paymentMethods: rawPayments
          .whereType<Map<String, dynamic>>()
          .map((p) => UserPaymentMethod.fromJson(p))
          .toList(),
    );
  }
}
