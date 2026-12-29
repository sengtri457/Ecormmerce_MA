import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/payment_models.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/promotion_validation.dart';
import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/models/review_models.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/address_repository.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/repositories/checkout_repository.dart';
import 'package:ecormmerce_ma/repositories/order_repository.dart';
import 'package:ecormmerce_ma/repositories/payment_repository.dart';
import 'package:ecormmerce_ma/repositories/promotion_repository.dart';
import 'package:ecormmerce_ma/repositories/recommendation_repository.dart';
import 'package:ecormmerce_ma/repositories/refund_repository.dart';
import 'package:ecormmerce_ma/repositories/review_repository.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
import 'package:khqr_sdk/khqr_sdk.dart';

import 'khqr_fixtures.dart';

class FakeAuthRepository implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();
  bool requireEmailConfirmation = false;
  String? lastResetEmail;
  String? newPassword;
  AuthSessionUser? googleUser;
  bool cancelGoogleSignIn = false;
  Object? googleSignInError;
  Completer<void>? googleSignInGate;
  int googleSignInCalls = 0;
  int signOutCalls = 0;

  /// What the app sees when a reset link opens it.
  void openResetLink() {
    _user = const AuthSessionUser(
      id: 'user-fake-1',
      email: 'customer@ma-atelier.test',
      isPasswordRecovery: true,
    );
    _ctrl.add(_user);
  }

  void openExpiredLink() => _ctrl.addError(const AuthLinkException());

  /// When set, [signUp] waits on it.
  Completer<void>? signUpGate;

  /// A real token lets the live tests sign in without Supabase.
  final String accessToken;

  FakeAuthRepository({
    bool signedIn = false,
    AuthSessionUser? user,
    this.accessToken = 'fake-jwt-token',
  }) : _user = signedIn
           ? (user ??
                 const AuthSessionUser(
                   id: 'user-fake-1',
                   email: 'customer@ma-atelier.test',
                   fullName: 'Chan Lina',
                 ))
           : null;

  @override
  String? get currentAccessToken => _user != null ? accessToken : null;

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _ctrl.stream;

  @override
  Future<bool> refreshSession() async => _user != null;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthSessionUser(
      id: 'user-fake-1',
      email: email.trim(),
      fullName: 'Chan Lina',
    );
    _ctrl.add(_user);
    return _user!;
  }

  @override
  Future<AuthSessionUser?> signInWithGoogle() async {
    googleSignInCalls++;
    await googleSignInGate?.future;
    if (googleSignInError != null) {
      throw googleSignInError!;
    }
    if (cancelGoogleSignIn) {
      return null;
    }
    _user =
        googleUser ??
        const AuthSessionUser(
          id: 'user-google-1',
          email: 'google@clothesdev.test',
          fullName: 'Google Shopper',
          avatarUrl: 'https://lh3.googleusercontent.com/a/avatar',
        );
    _ctrl.add(_user);
    return _user;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await signUpGate?.future;
    if (requireEmailConfirmation) {
      return const AuthSignUpResult(
        user: null,
        requiresEmailConfirmation: true,
      );
    }
    _user = AuthSessionUser(
      id: 'user-fake-1',
      email: email.trim(),
      fullName: fullName.trim(),
    );
    _ctrl.add(_user);
    return AuthSignUpResult(user: _user, requiresEmailConfirmation: false);
  }

  @override
  Future<void> resetPasswordForEmail(String email) async {
    lastResetEmail = email;
  }

  @override
  Future<void> updatePassword(String password) async {
    newPassword = password;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    _user = null;
    _ctrl.add(null);
  }
}

class FakeUserRepository implements UserRepository {
  UserProfile profile;
  Map<String, String?>? lastUpdate;

  FakeUserRepository({UserProfile? profile})
    : profile =
          profile ??
          UserProfile(
            id: 'user-fake-1',
            fullName: 'Chan Lina',
            email: 'customer@ma-atelier.test',
            phoneNumber: '+85512345678',
            avatarUrl: '',
            tier: 'MEMBER',
            ordersCount: 0,
            wishlistCount: 0,
            addressesCount: 0,
          );

  /// The message the backend refuses to delete the account with.
  String? deleteRefusal;
  bool deleted = false;

  /// Makes loading the profile fail.
  bool failProfile = false;

  @override
  Future<void> deleteCurrentUser() async {
    if (deleteRefusal case final message?) {
      throw ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: message,
      );
    }
    deleted = true;
  }

  @override
  Future<UserProfile> getCurrentUserProfile() async {
    if (failProfile) {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'NETWORK_ERROR',
        message: 'offline',
      );
    }
    return profile;
  }

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) async {
    lastUpdate = {
      'fullName': fullName,
      'phoneNumber': phoneNumber,
      'avatarUrl': avatarUrl,
    };
    profile = profile.copyWith(
      fullName: fullName ?? profile.fullName,
      phoneNumber: phoneNumber ?? profile.phoneNumber,
      avatarUrl: avatarUrl ?? profile.avatarUrl,
    );
    return profile;
  }
}

List<Product> defaultFakeProducts() => [
  Product.fromApiJson({
    'id': 101,
    'uuidId': 'prod-uuid-101',
    'title': 'Structured Wool Blazer',
    'brand': 'MA ATELIER',
    'category': 'women',
    'subcategory': {'id': 'sub-w-coats', 'slug': 'coats', 'name': 'Coats'},
    'basePrice': 120.0,
    'originalPrice': 150.0,
    'discountPercent': 20,
    'rating': 4.8,
    'reviewCount': 24,
    'isNew': true,
    'isFeatured': true,
    'description': 'Tailored virgin wool blazer.',
    'material': '100% Virgin Wool',
    'care': 'Dry clean only',
    'images': [
      {'id': 'img-1', 'imageUrl': '', 'displayOrder': 0},
    ],
    'variants': [
      {
        'id': 'var-101-s',
        'sku': 'BLZ-BLK-S',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'S',
        'stockQuantity': 0,
      },
      {
        'id': 'var-101-m',
        'sku': 'BLZ-BLK-M',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'M',
        'stockQuantity': 5,
      },
    ],
  }),
  Product.fromApiJson({
    'id': 102,
    'uuidId': 'prod-uuid-102',
    'title': 'Cashmere Knit Sweater',
    'brand': 'MA STUDIO',
    'category': 'men',
    'subcategory': {'id': 'sub-m-knits', 'slug': 'knits', 'name': 'Knits'},
    'basePrice': 95.0,
    'originalPrice': 95.0,
    'discountPercent': 0,
    'rating': 4.6,
    'reviewCount': 12,
    'isNew': true,
    'isFeatured': true,
    'description': 'Soft brushed cashmere knit.',
    'material': '100% Cashmere',
    'care': 'Hand wash cold',
    'images': [
      {'id': 'img-2', 'imageUrl': '', 'displayOrder': 0},
    ],
    'variants': [
      {
        'id': 'var-102-m',
        'sku': 'KNT-CHR-M',
        'colorName': 'Charcoal',
        'colorHex': '#333333',
        'size': 'M',
        'stockQuantity': 8,
      },
    ],
  }),
];

class FakeStorefrontRepository implements StorefrontRepository {
  final List<Product> products;
  final PublicStoreSettings settings;

  FakeStorefrontRepository({
    List<Product>? products,
    PublicStoreSettings? settings,
  }) : products = products ?? defaultFakeProducts(),
       settings =
           settings ??
           const PublicStoreSettings(
             storeName: 'ClothesDev',
             supportEmail: 'concierge@ma-atelier.test',
             supportPhone: '+855 23 900 100',
             currency: 'USD',
             standardShippingFee: 2.5,
             freeShippingThreshold: 100.0,
             refundWindowDays: 7,
             refundPolicySummary:
                 'Eligible for refund within 7 days of payment confirmation.',
           );

  /// The real backend lists departments without their categories.
  bool departmentsIncludeCategories = true;

  /// When set, [getDepartments] waits on it.
  Completer<void>? departmentsGate;

  /// When set, [getCategoriesByDepartment] waits on it.
  Completer<void>? categoriesGate;
  bool failCategories = false;
  int categoryRequests = 0;

  /// When set, every department returns these categories.
  List<CategoryItem>? categories;

  /// When set, [getDepartmentProducts] waits on it.
  Completer<void>? departmentProductsGate;
  int homeProductRequests = 0;
  int departmentProductRequests = 0;

  List<StoreBanner> banners = const [
    StoreBanner(
      id: 'banner-1',
      title: 'AUTUMN ATELIER EDIT',
      subtitle: 'Curated pieces for the season',
      imageUrl: '',
      displayOrder: 1,
      isActive: true,
    ),
  ];

  List<CategoryItem> _embeddedCategories(String deptSlug) =>
      departmentsIncludeCategories ? _pillarsFor(deptSlug) : const [];

  static List<CategoryItem> _pillarsFor(String deptSlug) => [
    CategoryItem(
      id: 'cat-$deptSlug-clothes',
      department: deptSlug,
      name: 'CLOTHES',
      slug: 'clothes',
      image: '',
      subcategories: [
        Subcategory(id: 'sub-$deptSlug-coats', name: 'Coats'),
        Subcategory(id: 'sub-$deptSlug-knits', name: 'Knits'),
      ],
    ),
    CategoryItem(
      id: 'cat-$deptSlug-shoes',
      department: deptSlug,
      name: 'SHOES',
      slug: 'shoes',
      image: '',
      subcategories: [Subcategory(id: 'sub-$deptSlug-boots', name: 'Boots')],
    ),
    CategoryItem(
      id: 'cat-$deptSlug-accessories',
      department: deptSlug,
      name: 'ACCESSORIES',
      slug: 'accessories',
      image: '',
      subcategories: [Subcategory(id: 'sub-$deptSlug-bags', name: 'Bags')],
    ),
  ];

  @override
  Future<List<StoreBanner>> getBanners() async => banners;

  @override
  Future<PublicStoreSettings> getSettings() async => settings;

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async {
    await departmentsGate?.future;
    return _departments;
  }

  List<DepartmentTaxonomy> get _departments => [
    DepartmentTaxonomy(
      id: 'dept-women',
      name: 'Women',
      slug: 'women',
      displayOrder: 1,
      categories: _embeddedCategories('women'),
    ),
    DepartmentTaxonomy(
      id: 'dept-men',
      name: 'Men',
      slug: 'men',
      displayOrder: 2,
      categories: _embeddedCategories('men'),
    ),
    DepartmentTaxonomy(
      id: 'dept-kids',
      name: 'Kids',
      slug: 'kids',
      displayOrder: 3,
      categories: _embeddedCategories('kids'),
    ),
    DepartmentTaxonomy(
      id: 'dept-accessories',
      name: 'Accessories',
      slug: 'accessories',
      displayOrder: 4,
      categories: _embeddedCategories('accessories'),
    ),
  ];

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async {
    categoryRequests++;
    await categoriesGate?.future;
    if (failCategories) throw Exception('categories unavailable');
    final slug = departmentSlug.isNotEmpty
        ? departmentSlug
        : departmentId.replaceFirst('dept-', '');
    return categories ?? _pillarsFor(slug);
  }

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async {
    homeProductRequests++;
    return HomePageProducts(
      exclusiveProducts: products,
      bestSellingProducts: products.reversed.toList(),
    );
  }

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async {
    departmentProductRequests++;
    await departmentProductsGate?.future;
    return DepartmentProducts(
      newProducts: products,
      trendingProducts: products.reversed.toList(),
    );
  }
}

class FakeCatalogRepository implements CatalogRepository {
  final List<Product> products;

  FakeCatalogRepository({List<Product>? products})
    : products = products ?? defaultFakeProducts();

  /// When set, [getProductById] waits on it.
  Completer<void>? detailGate;
  bool failDetail = false;
  bool failProducts = false;
  int productRequests = 0;
  bool hasNextPage = false;
  CatalogProductQuery? lastQuery;

  @override
  Future<List<String>> getAvailableColors() async => const ['Black', 'Ivory'];

  @override
  Future<List<String>> getAvailableSizes() async => const [
    'XS',
    'S',
    'M',
    'L',
    'XL',
  ];

  @override
  Future<Product> getProductById(int id) async {
    await detailGate?.future;
    if (failDetail) {
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Service unavailable',
      );
    }
    return products.firstWhere((p) => p.id == id, orElse: () => products.first);
  }

  @override
  Future<PaginationResponse<Product>> getProducts(
    CatalogProductQuery query,
  ) async {
    lastQuery = query;
    productRequests++;
    if (failProducts) {
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Service unavailable',
      );
    }
    Iterable<Product> filtered = products;
    final term = query.searchTerm?.trim().toLowerCase();
    if (term != null && term.isNotEmpty) {
      filtered = filtered.where(
        (p) =>
            p.title.toLowerCase().contains(term) ||
            p.brand.toLowerCase().contains(term),
      );
    }
    if (query.minPrice != null) {
      filtered = filtered.where((p) => p.price >= query.minPrice!);
    }
    if (query.maxPrice != null) {
      filtered = filtered.where((p) => p.price <= query.maxPrice!);
    }
    final list = filtered.toList();
    return PaginationResponse<Product>(
      statusCode: 200,
      message: 'OK',
      page: query.page + 1,
      size: query.size,
      totalElements: list.length,
      totalPages: 1,
      first: true,
      last: true,
      empty: list.isEmpty,
      hasNext: hasNextPage,
      hasPrevious: false,
      payload: list,
    );
  }
}

class FakeReviewRepository implements ReviewRepository {
  final bool eligibleToReview;
  bool failLoad = false;
  final Map<int, List<ProductReview>> _reviews = {};

  FakeReviewRepository({this.eligibleToReview = true});

  @override
  Future<ProductReview> createReview(
    int productId, {
    required double rating,
    String? title,
    String? comment,
  }) async {
    final review = ProductReview(
      id: 'rev-${DateTime.now().microsecondsSinceEpoch}',
      productId: productId,
      reviewerName: 'Chan Lina',
      rating: rating,
      title: title,
      comment: comment,
      verifiedPurchase: true,
    );
    _reviews.putIfAbsent(productId, () => []).add(review);
    return review;
  }

  @override
  Future<void> deleteReview(int productId, String reviewId) async {
    _reviews[productId]?.removeWhere((r) => r.id == reviewId);
  }

  @override
  Future<CustomerProductReviewStatus> getMyReviewStatus(int productId) async {
    final existing = _reviews[productId]?.firstOrNull;
    return CustomerProductReviewStatus(
      productId: productId,
      eligibleToReview: eligibleToReview,
      hasReviewed: existing != null,
      review: existing,
    );
  }

  @override
  Future<PaginationResponse<ProductReview>> getProductReviews(
    int productId, {
    int page = 0,
    int size = 10,
  }) async {
    if (failLoad) {
      throw const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Server error',
      );
    }
    final list = _reviews[productId] ?? const [];
    return PaginationResponse<ProductReview>(
      statusCode: 200,
      message: 'OK',
      page: page + 1,
      size: size,
      totalElements: list.length,
      totalPages: 1,
      first: true,
      last: true,
      empty: list.isEmpty,
      hasNext: false,
      hasPrevious: false,
      payload: list,
    );
  }

  @override
  Future<ProductRatingSummary> getRatingSummary(int productId) async {
    final list = _reviews[productId] ?? const [];
    if (list.isEmpty) {
      return ProductRatingSummary(
        productId: productId,
        averageRating: 4.8,
        reviewCount: 0,
        ratingDistribution: const {},
      );
    }
    final avg = list.fold<double>(0, (sum, r) => sum + r.rating) / list.length;
    return ProductRatingSummary(
      productId: productId,
      averageRating: double.parse(avg.toStringAsFixed(1)),
      reviewCount: list.length,
      ratingDistribution: const {},
    );
  }

  @override
  Future<ProductReview> updateReview(
    int productId,
    String reviewId, {
    required double rating,
    String? title,
    String? comment,
  }) async {
    await deleteReview(productId, reviewId);
    return createReview(
      productId,
      rating: rating,
      title: title,
      comment: comment,
    );
  }
}

class FakeWishlistRepository implements WishlistRepository {
  final List<WishlistItem> items;
  final List<Product> catalog;

  FakeWishlistRepository({List<WishlistItem>? items, List<Product>? catalog})
    : items = List<WishlistItem>.from(items ?? const []),
      catalog = catalog ?? defaultFakeProducts();

  @override
  Future<WishlistItem> addToWishlist(int productId) async {
    final existing = items.where((i) => i.productId == productId).firstOrNull;
    if (existing != null) return existing;
    final prod = catalog.firstWhere(
      (p) => p.id == productId,
      orElse: () => catalog.first,
    );
    final item = WishlistItem.fromProduct(prod);
    items.add(item);
    return item;
  }

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async {
    final exists = items.any((i) => i.productId == productId);
    return WishlistCheckResult(productId: productId, inWishlist: exists);
  }

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async {
    return PaginationResponse<WishlistItem>(
      statusCode: 200,
      message: 'OK',
      page: page + 1,
      size: size,
      totalElements: items.length,
      totalPages: 1,
      first: true,
      last: true,
      empty: items.isEmpty,
      hasNext: false,
      hasPrevious: false,
      payload: List<WishlistItem>.from(items),
    );
  }

  @override
  Future<void> removeFromWishlist(int productId) async {
    items.removeWhere((i) => i.productId == productId);
  }
}

class FakeCartRepository implements CartRepository {
  final List<CartItem> items;
  final double shippingFee;
  final double freeShippingThreshold;
  final FakeWishlistRepository? wishlistRepo;
  final List<Product> catalog;
  int _nextId = 1;

  /// When set, [addItem] waits on it so tests can observe the in-flight state.
  Completer<void>? addItemGate;
  int addItemCalls = 0;
  ApiException? addItemError;
  final Set<String> soldOutVariantIds = {};

  /// When set, [getCurrentCart] waits on it.
  Completer<void>? loadGate;

  /// When set, [updateItem] waits on it.
  Completer<void>? updateItemGate;
  int updateItemCalls = 0;
  ApiException? updateItemError;

  FakeCartRepository({
    List<CartItem>? items,
    this.shippingFee = 2.5,
    this.freeShippingThreshold = 100.0,
    this.wishlistRepo,
    List<Product>? catalog,
  }) : items = List<CartItem>.from(items ?? const []),
       catalog = catalog ?? defaultFakeProducts();

  CartModel buildModel() {
    final selected = items.where((i) => i.isSelected).toList();
    final subtotal = selected.fold<double>(
      0.0,
      (sum, i) => sum + (i.price * i.quantity),
    );
    final resolvedShipping = selected.isEmpty
        ? 0.0
        : (subtotal >= freeShippingThreshold ? 0.0 : shippingFee);
    return CartModel(
      items: List<CartItem>.from(items),
      totalLineItems: items.length,
      totalQuantity: items.fold<int>(0, (sum, i) => sum + i.quantity),
      selectedQuantity: selected.fold<int>(0, (sum, i) => sum + i.quantity),
      estimatedSubtotal: subtotal,
      estimatedShippingFee: resolvedShipping,
      freeShippingThreshold: freeShippingThreshold,
      estimatedTotal: subtotal + resolvedShipping,
    );
  }

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async {
    addItemCalls++;
    await addItemGate?.future;
    if (addItemError case final error?) throw error;
    if (soldOutVariantIds.contains(variantId)) {
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'Requested quantity exceeds available stock.',
      );
    }
    final idx = items.indexWhere((i) => i.variantId == variantId);
    if (idx != -1) {
      items[idx] = items[idx].copyWith(
        quantity: items[idx].quantity + quantity,
      );
      return buildModel();
    }
    Product? foundProduct;
    ProductVariant? foundVariant;
    for (final p in catalog) {
      for (final v in p.variants) {
        if (v.id == variantId) {
          foundProduct = p;
          foundVariant = v;
          break;
        }
      }
      if (foundVariant != null) break;
    }
    final prod = foundProduct ?? catalog.first;
    final price = prod.effectivePriceFor(foundVariant);
    items.add(
      CartItem(
        id: 'ci-${_nextId++}',
        productId: prod.id,
        productUuid: prod.uuidId,
        variantId: variantId,
        sku: foundVariant?.sku ?? 'SKU-$variantId',
        title: prod.title,
        brand: prod.brand,
        price: price,
        originalPrice: prod.originalPrice,
        color: foundVariant?.colorName ?? 'Black',
        size: foundVariant?.size ?? 'M',
        quantity: quantity,
        availableStock: foundVariant?.stockQuantity ?? 10,
        imageUrl: prod.images.isNotEmpty ? prod.images.first : '',
      ),
    );
    return buildModel();
  }

  @override
  Future<void> clearCart() async {
    items.clear();
  }

  @override
  Future<CartModel> getCurrentCart() async {
    await loadGate?.future;
    return buildModel();
  }

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async {
    final idx = items.indexWhere((i) => i.id == cartItemId);
    if (idx != -1) {
      final removed = items.removeAt(idx);
      await wishlistRepo?.addToWishlist(removed.productId);
    }
    return buildModel();
  }

  @override
  Future<CartModel> removeItem(String cartItemId) async {
    items.removeWhere((i) => i.id == cartItemId);
    return buildModel();
  }

  @override
  Future<CartModel> selectAll(bool selected) async {
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].copyWith(isSelected: selected);
    }
    return buildModel();
  }

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async {
    updateItemCalls++;
    await updateItemGate?.future;
    if (updateItemError case final error?) throw error;
    final idx = items.indexWhere((i) => i.id == cartItemId);
    if (idx != -1) {
      items[idx] = items[idx].copyWith(
        quantity: quantity ?? items[idx].quantity,
        isSelected: selected ?? items[idx].isSelected,
      );
    }
    return buildModel();
  }
}

class FakePromotionRepository implements PromotionRepository {
  /// When set, every code is refused with it.
  String? rejection;

  @override
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  }) async {
    final normalized = code.trim().toUpperCase();
    if (rejection case final message?) {
      return PromotionValidation(
        code: normalized,
        valid: false,
        evaluatedSubtotal: subtotal,
        message: message,
      );
    }
    if (normalized == 'FIRST20') {
      final discount = subtotal < 20.0 ? subtotal : 20.0;
      return PromotionValidation(
        promotionId: 'promo-first20',
        code: 'FIRST20',
        valid: true,
        discountType: 'FIXED',
        discountValue: 20.0,
        evaluatedSubtotal: subtotal,
        discountAmount: discount,
        message: 'Applied \$20 off your first order.',
      );
    }
    if (normalized == 'VIP10') {
      final discount = double.parse((subtotal * 0.10).toStringAsFixed(2));
      return PromotionValidation(
        promotionId: 'promo-vip10',
        code: 'VIP10',
        valid: true,
        discountType: 'PERCENTAGE',
        discountValue: 10.0,
        evaluatedSubtotal: subtotal,
        discountAmount: discount,
        message: 'Applied 10% VIP discount.',
      );
    }
    return PromotionValidation(
      code: normalized,
      valid: false,
      evaluatedSubtotal: subtotal,
      message: 'Promo code is invalid or expired.',
    );
  }
}

class FakeAddressRepository implements AddressRepository {
  final List<UserAddress> addresses;
  ApiException? loadError;
  int _nextId = 1;

  FakeAddressRepository({List<UserAddress>? addresses})
    : addresses = List<UserAddress>.from(addresses ?? const []);

  @override
  Future<UserAddress> createAddress(UserAddress address) async {
    final isFirst = addresses.isEmpty;
    final shouldBeDefault = isFirst || address.isDefault;
    if (shouldBeDefault) {
      for (var i = 0; i < addresses.length; i++) {
        addresses[i] = addresses[i].copyWith(isDefault: false);
      }
    }
    final created = address.copyWith(
      id: address.id.isNotEmpty ? address.id : 'addr-${_nextId++}',
      isDefault: shouldBeDefault,
    );
    addresses.add(created);
    return created;
  }

  @override
  Future<void> deleteAddress(String addressId) async {
    final idx = addresses.indexWhere((a) => a.id == addressId);
    if (idx == -1) return;
    if (addresses[idx].isDefault && addresses.length > 1) {
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'Set another default address before deleting this one.',
      );
    }
    addresses.removeAt(idx);
  }

  @override
  Future<UserAddress> getAddressById(String addressId) async =>
      addresses.firstWhere((a) => a.id == addressId);

  @override
  Future<List<UserAddress>> getAddresses() async {
    if (loadError case final error?) throw error;
    return List<UserAddress>.from(addresses);
  }

  @override
  Future<void> setDefaultAddress(String addressId) async {
    for (var i = 0; i < addresses.length; i++) {
      addresses[i] = addresses[i].copyWith(
        isDefault: addresses[i].id == addressId,
      );
    }
  }

  @override
  Future<UserAddress> updateAddress(
    String addressId,
    UserAddress address,
  ) async {
    final idx = addresses.indexWhere((a) => a.id == addressId);
    if (idx != -1) {
      addresses[idx] = address.copyWith(id: addressId);
      return addresses[idx];
    }
    return address;
  }
}

class FakeOrderRepository implements OrderRepository {
  final Map<String, OrderDetail> orders = {};
  bool failCancel = false;
  bool failDetail = false;

  /// When set, cancelOrder waits for it before answering.
  Completer<void>? cancelGate;

  FakeOrderRepository({List<OrderDetail>? initialOrders}) {
    for (final order in initialOrders ?? const <OrderDetail>[]) {
      orders[order.orderId] = order;
    }
  }

  void putOrder(OrderDetail detail) {
    orders[detail.orderId] = detail;
  }

  /// The QR was paid just before the shopper asked for cash.
  bool paidBeforeSwitch = false;

  @override
  Future<CheckoutOrder> switchToCash(String orderId) async {
    final old = orders[orderId]!;
    final updated = CheckoutOrder(
      orderId: old.orderId,
      orderNumber: old.orderNumber,
      status: paidBeforeSwitch ? 'PAID' : 'PROCESSING',
      paymentMethod: paidBeforeSwitch ? 'BAKONG_KHQR' : 'CASH_ON_DELIVERY',
      subtotal: old.subtotal,
      shippingFee: old.shippingFee,
      discountAmount: old.discountAmount,
      totalAmount: old.totalAmount,
      items: old.items,
    );
    orders[orderId] = OrderDetail.fromCheckoutOrder(updated);
    return updated;
  }

  @override
  Future<OrderDetail> cancelOrder(String orderId, {String? note}) async {
    if (cancelGate != null) await cancelGate!.future;
    if (failCancel) {
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message:
            'Orders can only be cancelled by the customer while payment is pending.',
      );
    }
    final existing = orders[orderId];
    if (existing == null) {
      throw const ApiException(
        statusCode: 404,
        errorCode: 'NOT_FOUND',
        message: 'Order not found.',
      );
    }
    final updated = OrderDetail(
      orderId: existing.orderId,
      orderNumber: existing.orderNumber,
      status: OrderStatus.cancelled,
      subtotal: existing.subtotal,
      shippingFee: existing.shippingFee,
      discountAmount: existing.discountAmount,
      totalAmount: existing.totalAmount,
      shippingAddress: existing.shippingAddress,
      items: existing.items,
      estimatedShipDate: null,
      refundWindowDays: existing.refundWindowDays,
      createdAt: existing.createdAt,
      statusHistory: [
        OrderStatusHistoryEntry(
          id: 'hist-cancel',
          fromStatus: existing.status.apiValue,
          toStatus: OrderStatus.cancelled.apiValue,
          note: note ?? 'Cancelled by customer',
          changedAt: DateTime.now(),
        ),
        ...existing.statusHistory,
      ],
    );
    orders[orderId] = updated;
    return updated;
  }

  @override
  Future<OrderDetail> getOrderDetail(String orderId) async {
    if (failDetail) {
      throw const ApiException(
        statusCode: 0,
        errorCode: 'NETWORK_ERROR',
        message: ApiException.connectionMessage,
      );
    }
    final existing = orders[orderId];
    if (existing == null) {
      throw const ApiException(
        statusCode: 404,
        errorCode: 'NOT_FOUND',
        message: 'Order not found.',
      );
    }
    return existing;
  }

  @override
  Future<PaginationResponse<OrderSummary>> getOrders({
    OrderStatus? status,
    String? orderNumber,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    final list = orders.values
        .where((o) => status == null || o.status == status)
        .map(
          (o) => OrderSummary(
            orderId: o.orderId,
            orderNumber: o.orderNumber,
            status: o.status,
            itemCount: o.items.fold<int>(0, (sum, i) => sum + i.quantity),
            totalAmount: o.totalAmount,
            currency: o.currency,
            paymentMethod: o.paymentMethod,
            estimatedShipDate: o.estimatedShipDate,
            createdAt: o.createdAt,
          ),
        )
        .toList();
    return PaginationResponse<OrderSummary>(
      statusCode: 200,
      message: 'OK',
      page: page + 1,
      size: size,
      totalElements: list.length,
      totalPages: 1,
      first: true,
      last: true,
      empty: list.isEmpty,
      hasNext: false,
      hasPrevious: false,
      payload: list,
    );
  }
}

class FakeCheckoutRepository implements CheckoutRepository {
  final FakeCartRepository cartRepo;
  final FakeAddressRepository addressRepo;
  final FakePromotionRepository promoRepo;
  final FakeOrderRepository orderRepo;
  final Map<String, CheckoutOrder> _ordersByIdemKey = {};
  int _nextOrderSeq = 1;

  /// Empty means a backend that does not send payment methods yet.
  List<PaymentMethodOption> paymentMethods = const [];

  /// When set, previewing and placing an order both fail with it.
  ApiException? previewError;

  /// When set, [placeOrder] waits on it.
  Completer<void>? placeOrderGate;

  FakeCheckoutRepository({
    required this.cartRepo,
    required this.addressRepo,
    required this.promoRepo,
    required this.orderRepo,
  });

  @override
  Future<CheckoutOrder> placeOrder({
    required String shippingAddressId,
    required String idempotencyKey,
    String? promoCode,
    String? notes,
    String? paymentMethod,
  }) async {
    await placeOrderGate?.future;
    final existing = _ordersByIdemKey[idempotencyKey];
    if (existing != null) return existing;

    final preview = await previewCheckout(
      shippingAddressId: shippingAddressId,
      promoCode: promoCode,
      notes: notes,
    );
    final seq = (_nextOrderSeq++).toString().padLeft(3, '0');
    final isCash = paymentMethod == PaymentMethod.cashOnDelivery.apiValue;
    final order = CheckoutOrder(
      orderId: 'ord-fake-$seq',
      orderNumber: 'MA-20261221-$seq',
      status: isCash ? 'PROCESSING' : 'PAYMENT_PENDING',
      paymentMethod: paymentMethod ?? PaymentMethod.bakongKhqr.apiValue,
      exchangeRate: 4100,
      currency: preview.currency,
      subtotal: preview.subtotal,
      shippingFee: preview.shippingFee,
      discountAmount: preview.discountAmount,
      totalAmount: preview.totalAmount,
      appliedPromoCode: preview.appliedPromoCode,
      shippingAddress: preview.shippingAddress,
      items: preview.items,
      notes: notes,
      estimatedShipDate: preview.estimatedShipDate,
      refundWindowDays: preview.refundWindowDays,
      paymentExpiresAt: isCash
          ? null
          : DateTime.now().add(const Duration(minutes: 15)),
      createdAt: DateTime.now(),
    );
    _ordersByIdemKey[idempotencyKey] = order;
    orderRepo.putOrder(OrderDetail.fromCheckoutOrder(order));
    cartRepo.items.removeWhere((i) => i.isSelected);
    return order;
  }

  @override
  Future<CheckoutPreview> previewCheckout({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  }) async {
    if (previewError case final error?) throw error;
    final cart = cartRepo.buildModel();
    final selected = cart.selectedItems;
    final addr = addressRepo.addresses
        .where((a) => a.id == shippingAddressId)
        .firstOrNull;
    double discount = 0.0;
    String? appliedCode;
    if (promoCode != null && promoCode.trim().isNotEmpty) {
      final promo = await promoRepo.validatePromotion(
        code: promoCode,
        subtotal: cart.estimatedSubtotal,
      );
      if (promo.valid) {
        discount = promo.discountAmount;
        appliedCode = promo.code;
      }
    }
    final total =
        (cart.estimatedSubtotal + cart.estimatedShippingFee - discount).clamp(
          0.0,
          double.infinity,
        );

    return CheckoutPreview(
      items: selected
          .map(
            (i) => CheckoutItemSnapshot(
              variantId: i.variantId ?? '',
              productId: i.productId,
              sku: i.sku ?? '',
              title: i.title,
              brand: i.brand,
              colorName: i.colorName,
              size: i.size,
              imageUrl: i.imageUrl,
              unitPrice: i.price,
              quantity: i.quantity,
              lineTotal: i.lineTotal,
            ),
          )
          .toList(),
      shippingAddress: addr != null
          ? ShippingAddressSnapshot(
              shippingAddressId: addr.id,
              recipientName: addr.recipientName,
              recipientPhone: addr.phone,
              street: addr.street,
              city: addr.city,
              country: addr.country,
            )
          : null,
      totalQuantity: cart.selectedQuantity,
      subtotal: cart.estimatedSubtotal,
      shippingFee: cart.estimatedShippingFee,
      discountAmount: discount,
      totalAmount: total,
      appliedPromoCode: appliedCode,
      currency: 'USD',
      availablePaymentMethods: paymentMethods,
      estimatedShipDate: '2026-12-23',
      refundWindowDays: 7,
    );
  }
}

class FakePaymentRepository implements PaymentRepository {
  final FakeOrderRepository orderRepo;
  final List<String> nextQrPayloads = [];
  bool startExpired = false;

  /// When set, verifyPayment waits for it before answering.
  Completer<void>? verifyGate;
  ApiException? verifyError;

  FakePaymentRepository({required this.orderRepo});

  KhqrPayment _buildPayment(String orderId, PaymentStatus status) {
    final order = orderRepo.orders[orderId];
    final amount = order?.totalAmount ?? 0.0;
    final currency = order?.currency ?? 'USD';
    final qrPayload =
        (status == PaymentStatus.pending && nextQrPayloads.isNotEmpty)
        ? nextQrPayloads.removeAt(0)
        : buildValidKhqrPayload(
            amount: amount > 0 ? amount : 1.0,
            currency: currency.toUpperCase() == 'KHR'
                ? KhqrCurrency.khr
                : KhqrCurrency.usd,
            billNumber: order?.orderNumber ?? orderId,
          );
    return KhqrPayment(
      paymentId: 'pay-$orderId',
      orderId: orderId,
      orderNumber: order?.orderNumber ?? orderId,
      orderStatus: status == PaymentStatus.paid ? 'PAID' : 'PAYMENT_PENDING',
      paymentStatus: status,
      amount: amount,
      currency: currency,
      qrPayload: qrPayload,
      deepLink: 'bakong://pay?order=$orderId',
      providerTransactionId: status == PaymentStatus.paid
          ? 'BAKONG-TXN-E2E'
          : null,
      expiresAt: DateTime.now().add(Duration(minutes: startExpired ? -1 : 15)),
    );
  }

  @override
  Future<KhqrPayment> getPaymentStatus(String orderId) async =>
      _buildPayment(orderId, PaymentStatus.pending);

  @override
  Future<KhqrPayment> initiateKhqr({
    required String orderId,
    String? currency,
  }) async => _buildPayment(orderId, PaymentStatus.pending);

  @override
  Future<KhqrPayment> verifyPayment(String orderId) async {
    if (verifyGate != null) await verifyGate!.future;
    if (verifyError case final error?) throw error;
    final existing = orderRepo.orders[orderId];
    if (existing != null) {
      orderRepo.putOrder(
        OrderDetail(
          orderId: existing.orderId,
          orderNumber: existing.orderNumber,
          status: OrderStatus.paid,
          paymentMethod: existing.paymentMethod,
          currency: existing.currency,
          paymentTransactionId: 'BAKONG-TXN-E2E',
          subtotal: existing.subtotal,
          shippingFee: existing.shippingFee,
          discountAmount: existing.discountAmount,
          totalAmount: existing.totalAmount,
          shippingAddress: existing.shippingAddress,
          items: existing.items,
          estimatedShipDate: existing.estimatedShipDate ?? '2026-12-23',
          refundWindowDays: existing.refundWindowDays ?? 7,
          refundEligibleUntil: DateTime.now().add(const Duration(days: 7)),
          createdAt: existing.createdAt,
          statusHistory: [
            OrderStatusHistoryEntry(
              id: 'hist-paid',
              fromStatus: OrderStatus.paymentPending.apiValue,
              toStatus: OrderStatus.paid.apiValue,
              note: 'Bakong KHQR verified',
              changedAt: DateTime.now(),
            ),
            ...existing.statusHistory,
          ],
        ),
      );
    }
    return _buildPayment(orderId, PaymentStatus.paid);
  }
}

class FakeRefundRepository implements RefundRepository {
  final FakeOrderRepository orderRepo;
  bool failLoad = false;
  final Map<String, RefundModel> refundsByOrder = {};
  final Map<String, RefundModel> refundsByIdemKey = {};

  FakeRefundRepository({required this.orderRepo});

  @override
  Future<RefundModel?> getOrderRefund(String orderId) async {
    if (failLoad) {
      throw const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Server error',
      );
    }
    return refundsByOrder[orderId];
  }

  @override
  Future<PaginationResponse<RefundModel>> getRefunds({
    RefundStatus? status,
    int page = 0,
    int size = 20,
    String sort = 'createdAt,desc',
  }) async {
    final list = refundsByOrder.values
        .where((r) => status == null || r.status == status)
        .toList();
    return PaginationResponse<RefundModel>(
      statusCode: 200,
      message: 'OK',
      page: page + 1,
      size: size,
      totalElements: list.length,
      totalPages: 1,
      first: true,
      last: true,
      empty: list.isEmpty,
      hasNext: false,
      hasPrevious: false,
      payload: list,
    );
  }

  @override
  Future<RefundModel> submitRefundRequest({
    required String orderId,
    required String reason,
    required String idempotencyKey,
    String? customerRefundAccount,
  }) async {
    final existingByKey = refundsByIdemKey[idempotencyKey];
    if (existingByKey != null) return existingByKey;
    final existingActive = refundsByOrder[orderId];
    if (existingActive != null && existingActive.status.isActive) {
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'An active refund request already exists for this order.',
      );
    }
    final order = orderRepo.orders[orderId];
    final refund = RefundModel(
      refundId: 'ref-$orderId',
      orderId: orderId,
      orderNumber: order?.orderNumber ?? orderId,
      status: RefundStatus.requested,
      orderStatus: order?.status,
      amount: order?.totalAmount ?? 0.0,
      currency: order?.currency ?? 'USD',
      reason: reason.trim(),
      customerRefundAccount: customerRefundAccount,
      createdAt: DateTime.now(),
    );
    refundsByOrder[orderId] = refund;
    refundsByIdemKey[idempotencyKey] = refund;
    return refund;
  }
}

class FakeRecommendationRepository implements RecommendationRepository {
  final List<Product> catalog;
  final List<int> recordedViews = [];
  final List<RecommendationEventPayload> recordedEvents = [];
  String? lastForYouDepartmentId;
  List<int> lastForYouRecentIds = const [];
  List<int> lastCrossSellSeedIds = const [];
  int forYouCalls = 0;
  int similarCalls = 0;
  int crossSellCalls = 0;
  bool failReads = false;
  List<RecommendedProductItem>? forYouOverride;
  List<RecommendedProductItem>? similarOverride;
  List<RecommendedProductItem>? crossSellOverride;

  FakeRecommendationRepository({List<Product>? catalog})
    : catalog = catalog ?? defaultFakeProducts();

  @override
  Future<RecommendationFeed> getForYou({
    int limit = 8,
    String? departmentId,
    List<int> recentProductIds = const [],
    List<int> excludeProductIds = const [],
  }) async {
    forYouCalls++;
    lastForYouDepartmentId = departmentId;
    lastForYouRecentIds = List<int>.from(recentProductIds);
    if (failReads) {
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Recommendation service unavailable',
      );
    }
    if (forYouOverride != null) {
      return RecommendationFeed(
        surface: RecommendationSurface.homeForYou,
        strategy: RecommendationStrategy.hybrid,
        items: forYouOverride!.take(limit).toList(),
      );
    }
    final excluded = excludeProductIds.toSet();
    final items = catalog
        .where((p) => !excluded.contains(p.id) && p.isAnyVariantInStock)
        .take(limit)
        .map(
          (p) => RecommendedProductItem(
            product: p,
            reason: recentProductIds.isNotEmpty
                ? 'Inspired by your recent views'
                : 'Trending now',
            score: 80.0,
            strategy: recentProductIds.isNotEmpty
                ? RecommendationStrategy.hybrid
                : RecommendationStrategy.trendingFallback,
          ),
        )
        .toList();
    return RecommendationFeed(
      surface: RecommendationSurface.homeForYou,
      strategy: recentProductIds.isNotEmpty
          ? RecommendationStrategy.hybrid
          : RecommendationStrategy.trendingFallback,
      items: items,
    );
  }

  @override
  Future<RecommendationFeed> getSimilarProducts(
    int productId, {
    int limit = 6,
  }) async {
    similarCalls++;
    if (failReads) {
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Recommendation service unavailable',
      );
    }
    if (similarOverride != null) {
      return RecommendationFeed(
        surface: RecommendationSurface.productSimilar,
        strategy: RecommendationStrategy.similar,
        items: similarOverride!
            .where((i) => i.product.id != productId)
            .take(limit)
            .toList(),
      );
    }
    final items = catalog
        .where((p) => p.id != productId && p.isAnyVariantInStock)
        .take(limit)
        .map(
          (p) => RecommendedProductItem(
            product: p,
            reason: 'Style with',
            score: 75.0,
            strategy: RecommendationStrategy.similar,
          ),
        )
        .toList();
    return RecommendationFeed(
      surface: RecommendationSurface.productSimilar,
      strategy: RecommendationStrategy.similar,
      items: items,
    );
  }

  @override
  Future<RecommendationFeed> getCartCrossSell({
    int limit = 6,
    List<int> seedProductIds = const [],
  }) async {
    crossSellCalls++;
    lastCrossSellSeedIds = List<int>.from(seedProductIds);
    if (failReads) {
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Recommendation service unavailable',
      );
    }
    if (crossSellOverride != null) {
      return RecommendationFeed(
        surface: RecommendationSurface.bagCrossSell,
        strategy: RecommendationStrategy.complementary,
        items: crossSellOverride!.take(limit).toList(),
      );
    }
    final seeds = seedProductIds.toSet();
    final items = catalog
        .where((p) => !seeds.contains(p.id) && p.isAnyVariantInStock)
        .take(limit)
        .map(
          (p) => RecommendedProductItem(
            product: p,
            reason: 'Complete your look',
            score: 70.0,
            strategy: RecommendationStrategy.complementary,
          ),
        )
        .toList();
    return RecommendationFeed(
      surface: RecommendationSurface.bagCrossSell,
      strategy: RecommendationStrategy.complementary,
      items: items,
    );
  }

  @override
  Future<void> recordProductView(int productId) async {
    recordedViews.add(productId);
  }

  @override
  Future<void> recordEvent(RecommendationEventPayload event) async {
    recordedEvents.add(event);
  }
}

class FakeAppHarness {
  final AppDependencies dependencies;
  final FakeAuthRepository authRepo;
  final FakeUserRepository userRepo;
  final FakeStorefrontRepository storefrontRepo;
  final FakeCatalogRepository catalogRepo;
  final FakeReviewRepository reviewRepo;
  final FakeWishlistRepository wishlistRepo;
  final FakeCartRepository cartRepo;
  final FakePromotionRepository promotionRepo;
  final FakeAddressRepository addressRepo;
  final FakeOrderRepository orderRepo;
  final FakeCheckoutRepository checkoutRepo;
  final FakePaymentRepository paymentRepo;
  final FakeRefundRepository refundRepo;
  final FakeRecommendationRepository recommendationRepo;

  FakeAppHarness({
    required this.dependencies,
    required this.authRepo,
    required this.userRepo,
    required this.storefrontRepo,
    required this.catalogRepo,
    required this.reviewRepo,
    required this.wishlistRepo,
    required this.cartRepo,
    required this.promotionRepo,
    required this.addressRepo,
    required this.orderRepo,
    required this.checkoutRepo,
    required this.paymentRepo,
    required this.refundRepo,
    required this.recommendationRepo,
  });
}

FakeAppHarness buildFakeAppHarness({
  bool signedIn = false,
  AppConfig? config,
  bool googleSignInEnabled = false,
  PublicStoreSettings? settings,
  List<Product>? products,
  List<CartItem>? initialCartItems,
  List<WishlistItem>? initialWishlistItems,
  List<UserAddress>? initialAddresses,
  List<OrderDetail>? initialOrders,
  UserProfile? userProfile,
}) {
  final resolvedProducts = products ?? defaultFakeProducts();
  final authRepo = FakeAuthRepository(signedIn: signedIn);
  final userRepo = FakeUserRepository(profile: userProfile);
  final storefrontRepo = FakeStorefrontRepository(
    products: resolvedProducts,
    settings: settings,
  );
  final catalogRepo = FakeCatalogRepository(products: resolvedProducts);
  final reviewRepo = FakeReviewRepository();
  final wishlistRepo = FakeWishlistRepository(
    items: initialWishlistItems,
    catalog: resolvedProducts,
  );
  final cartRepo = FakeCartRepository(
    items: initialCartItems,
    wishlistRepo: wishlistRepo,
    catalog: resolvedProducts,
  );
  final promotionRepo = FakePromotionRepository();
  final addressRepo = FakeAddressRepository(addresses: initialAddresses);
  final orderRepo = FakeOrderRepository(initialOrders: initialOrders);
  final checkoutRepo = FakeCheckoutRepository(
    cartRepo: cartRepo,
    addressRepo: addressRepo,
    promoRepo: promotionRepo,
    orderRepo: orderRepo,
  );
  final paymentRepo = FakePaymentRepository(orderRepo: orderRepo);
  final refundRepo = FakeRefundRepository(orderRepo: orderRepo);
  final recommendationRepo = FakeRecommendationRepository(
    catalog: resolvedProducts,
  );

  final resolvedConfig =
      config ??
      (googleSignInEnabled
          ? AppConfig.resolve(
              isAndroid: true,
              supabaseUrlOverride: 'https://proj.supabase.co',
              supabaseAnonKeyOverride: 'anon-key',
              googleWebClientIdOverride:
                  'test-web-client.apps.googleusercontent.com',
            )
          : AppConfig.resolve(isAndroid: false));

  final deps = AppDependencies.createDefault(
    config: resolvedConfig,
    authRepository: authRepo,
    userRepository: userRepo,
    storefrontRepository: storefrontRepo,
    catalogRepository: catalogRepo,
    reviewRepository: reviewRepo,
    wishlistRepository: wishlistRepo,
    cartRepository: cartRepo,
    promotionRepository: promotionRepo,
    addressRepository: addressRepo,
    checkoutRepository: checkoutRepo,
    paymentRepository: paymentRepo,
    orderRepository: orderRepo,
    refundRepository: refundRepo,
    recommendationRepository: recommendationRepo,
  );

  return FakeAppHarness(
    dependencies: deps,
    authRepo: authRepo,
    userRepo: userRepo,
    storefrontRepo: storefrontRepo,
    catalogRepo: catalogRepo,
    reviewRepo: reviewRepo,
    wishlistRepo: wishlistRepo,
    cartRepo: cartRepo,
    promotionRepo: promotionRepo,
    addressRepo: addressRepo,
    orderRepo: orderRepo,
    checkoutRepo: checkoutRepo,
    paymentRepo: paymentRepo,
    refundRepo: refundRepo,
    recommendationRepo: recommendationRepo,
  );
}

AppDependencies buildFakeAppDependencies({
  bool signedIn = false,
  AppConfig? config,
  bool googleSignInEnabled = false,
  List<Product>? products,
  List<CartItem>? initialCartItems,
  List<WishlistItem>? initialWishlistItems,
  List<UserAddress>? initialAddresses,
  List<OrderDetail>? initialOrders,
  UserProfile? userProfile,
}) => buildFakeAppHarness(
  signedIn: signedIn,
  config: config,
  googleSignInEnabled: googleSignInEnabled,
  products: products,
  initialCartItems: initialCartItems,
  initialWishlistItems: initialWishlistItems,
  initialAddresses: initialAddresses,
  initialOrders: initialOrders,
  userProfile: userProfile,
).dependencies;
