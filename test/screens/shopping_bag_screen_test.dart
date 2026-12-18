import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/promotion_validation.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/repositories/promotion_repository.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/services/mock_data_service.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  _TestAuthRepo({bool signedIn = false})
    : _user = signedIn
          ? const AuthSessionUser(id: 'uid-1', email: 'dara@example.com')
          : null;

  @override
  String? get currentAccessToken => _user == null ? null : 'jwt-token';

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
    _user = AuthSessionUser(id: 'uid-1', email: email);
    _ctrl.add(_user);
    return _user!;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async => AuthSignUpResult(user: _user, requiresEmailConfirmation: false);

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _ctrl.add(null);
  }
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: 'uid-1',
    fullName: 'Dara',
    email: 'dara@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 0,
    wishlistCount: 0,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

class _FakeStorefrontRepo implements StorefrontRepository {
  @override
  Future<List<StoreBanner>> getBanners() async => const [];

  @override
  Future<PublicStoreSettings> getSettings() async =>
      const PublicStoreSettings();

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async => const [];

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async => const [];

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async =>
      const HomePageProducts();

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async => const DepartmentProducts();
}

class _FakeCatalogRepo implements CatalogRepository {
  @override
  Future<List<String>> getAvailableSizes() async => const ['M'];

  @override
  Future<Product> getProductById(int id) async => throw UnimplementedError();

  @override
  Future<PaginationResponse<Product>> getProducts(
    CatalogProductQuery query,
  ) async => PaginationResponse<Product>(
    statusCode: 200,
    message: 'OK',
    page: 1,
    size: 20,
    totalElements: 0,
    totalPages: 1,
    first: true,
    last: true,
    empty: true,
    hasNext: false,
    hasPrevious: false,
    payload: const [],
  );
}

class _FakeWishlistRepo implements WishlistRepository {
  final List<WishlistItem> items;

  _FakeWishlistRepo([List<WishlistItem>? initial])
    : items = initial ?? <WishlistItem>[];

  @override
  Future<WishlistItem> addToWishlist(int productId) async {
    final added = WishlistItem(
      productId: productId,
      title: 'Saved Coat',
      brand: 'MA Atelier',
      basePrice: 80.0,
      originalPrice: 100.0,
      inStock: true,
    );
    items.add(added);
    return added;
  }

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async =>
      WishlistCheckResult(
        productId: productId,
        inWishlist: items.any((e) => e.productId == productId),
      );

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async => PaginationResponse<WishlistItem>(
    statusCode: 200,
    message: 'OK',
    page: 1,
    size: 20,
    totalElements: items.length,
    totalPages: 1,
    first: true,
    last: true,
    empty: items.isEmpty,
    hasNext: false,
    hasPrevious: false,
    payload: List<WishlistItem>.from(items),
  );

  @override
  Future<void> removeFromWishlist(int productId) async {
    items.removeWhere((e) => e.productId == productId);
  }
}

class _FakeCartRepo implements CartRepository {
  CartModel cart;
  final List<String> addedVariantIds = [];
  String? movedToWishlistId;

  _FakeCartRepo(this.cart);

  CartModel _recalculate(List<CartItem> items) {
    final totalQty = items.fold<int>(0, (sum, i) => sum + i.quantity);
    final selectedQty = items
        .where((i) => i.isSelected)
        .fold<int>(0, (sum, i) => sum + i.quantity);
    final subtotal = items
        .where((i) => i.isSelected && i.available)
        .fold<double>(0.0, (sum, i) => sum + (i.price * i.quantity));
    final shipping = subtotal <= 0
        ? 0.0
        : (subtotal >= 100.0 ? 0.0 : 2.50);
    return CartModel(
      items: items,
      totalLineItems: items.length,
      totalQuantity: totalQty,
      selectedQuantity: selectedQty,
      estimatedSubtotal: subtotal,
      estimatedShippingFee: shipping,
      freeShippingThreshold: 100.0,
      estimatedTotal: subtotal + shipping,
      currency: 'USD',
      pricingNote: 'Authoritative totals recalculated at checkout.',
    );
  }

  @override
  Future<CartModel> getCurrentCart() async => cart;

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async {
    addedVariantIds.add(variantId);
    final nextItems = [
      ...cart.items,
      CartItem(
        id: 'ci-new',
        productId: 101,
        variantId: variantId,
        sku: 'COAT-M',
        title: 'Wool Coat',
        brand: 'MA Atelier',
        price: 80.0,
        originalPrice: 100.0,
        color: 'Black',
        size: 'M',
        quantity: quantity,
        availableStock: 4,
        available: true,
        imageUrl: '',
        isSelected: true,
      ),
    ];
    cart = _recalculate(nextItems);
    return cart;
  }

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async {
    final nextItems = cart.items.map((i) {
      if (i.id != cartItemId) return i;
      return i.copyWith(
        quantity: quantity ?? i.quantity,
        isSelected: selected ?? i.isSelected,
      );
    }).toList();
    cart = _recalculate(nextItems);
    return cart;
  }

  @override
  Future<CartModel> selectAll(bool selected) async {
    cart = _recalculate(
      cart.items.map((i) => i.copyWith(isSelected: selected)).toList(),
    );
    return cart;
  }

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async {
    movedToWishlistId = cartItemId;
    cart = _recalculate(
      cart.items.where((i) => i.id != cartItemId).toList(),
    );
    return cart;
  }

  @override
  Future<CartModel> removeItem(String cartItemId) async {
    cart = _recalculate(
      cart.items.where((i) => i.id != cartItemId).toList(),
    );
    return cart;
  }

  @override
  Future<void> clearCart() async {
    cart = const CartModel.empty();
  }
}

class _FakePromoRepo implements PromotionRepository {
  @override
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  }) async {
    if (code == 'VIP10') {
      return PromotionValidation(
        promotionId: 'promo-vip',
        code: 'VIP10',
        valid: true,
        discountType: 'PERCENTAGE',
        discountValue: 10.0,
        evaluatedSubtotal: subtotal,
        discountAmount: 8.0,
        message: '10% VIP discount applied',
      );
    }
    return PromotionValidation(
      code: code,
      valid: false,
      evaluatedSubtotal: subtotal,
      discountAmount: 0.0,
      message: 'Invalid code',
    );
  }
}

void main() {
  CartModel sampleServerCart() => CartModel(
    items: [
      CartItem(
        id: 'ci-uuid-1',
        productId: 101,
        variantId: 'var-uuid-1',
        sku: 'COAT-BLK-M',
        title: 'Atelier Wool Coat',
        brand: 'MA Atelier',
        price: 80.0,
        originalPrice: 100.0,
        color: 'Black',
        size: 'M',
        quantity: 1,
        availableStock: 5,
        available: true,
        imageUrl: '',
        isSelected: true,
      ),
    ],
    totalLineItems: 1,
    totalQuantity: 1,
    selectedQuantity: 1,
    estimatedSubtotal: 80.0,
    estimatedShippingFee: 2.50,
    freeShippingThreshold: 100.0,
    estimatedTotal: 82.50,
    pricingNote: 'Authoritative totals recalculated at checkout.',
  );

  testWidgets('ShoppingBagScreen prompts guests to sign in', (tester) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: false),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo(),
      cartRepository: _FakeCartRepo(sampleServerCart()),
      promotionRepository: _FakePromoRepo(),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: ShoppingBagScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SIGN IN TO VIEW YOUR BAG'), findsOneWidget);
    await tester.tap(find.text('SIGN IN'));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('ShoppingBagScreen renders server shipping, promo validation, move-to-wishlist, and CheckoutScreen navigation', (
    tester,
  ) async {
    final cartRepo = _FakeCartRepo(sampleServerCart());
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: true),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo(),
      cartRepository: cartRepo,
      promotionRepository: _FakePromoRepo(),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: ShoppingBagScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Server values + empty initial promo field (no prefilled FIRST20)
    expect(find.text('ATELIER WOOL COAT'), findsOneWidget);
    expect(find.text('BLACK · SIZE: M'), findsOneWidget);
    expect(find.text('Add \$20 more for FREE shipping'), findsOneWidget);
    expect(find.text('\$2.50'), findsOneWidget);
    expect(find.text('PROCEED TO CHECKOUT • \$82.50'), findsOneWidget);
    expect(find.text('FIRST20'), findsNothing);

    // Validate promo code
    await tester.enterText(find.byType(TextField).first, 'VIP10');
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();

    expect(find.text('10% VIP discount applied'), findsOneWidget);
    expect(find.text('-\$8'), findsOneWidget);
    expect(find.text('PROCEED TO CHECKOUT • \$74.50'), findsOneWidget);

    // Checkout navigates to CheckoutScreen (never fake #MA-99214 dialog)
    await tester.ensureVisible(find.text('PROCEED TO CHECKOUT • \$74.50'));
    await tester.tap(find.text('PROCEED TO CHECKOUT • \$74.50'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(find.text('Promo (VIP10)'), findsOneWidget);
    expect(find.text('#MA-99214'), findsNothing);

    // Return to ShoppingBagScreen and test atomic Move to Wishlist
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('MOVE TO WISHLIST'));
    await tester.tap(find.text('MOVE TO WISHLIST'));
    await tester.pumpAndSettle();

    expect(cartRepo.movedToWishlistId, 'ci-uuid-1');
    expect(find.text('YOUR BAG IS EMPTY'), findsOneWidget);
  });

  testWidgets('MainNavScreen binds bag badge to CartController and WishlistScreen dispatches variantId to CartController', (
    tester,
  ) async {
    final mockService = MockDataService();
    final previousProducts = List<Product>.from(mockService.products);
    final wishlistItem = WishlistItem.fromJson({
      'productId': 101,
      'title': 'Atelier Wool Coat',
      'brand': 'MA Atelier',
      'basePrice': 80.0,
      'originalPrice': 100.0,
      'inStock': true,
      'variants': [
        {
          'id': 'var-uuid-m',
          'sku': 'COAT-BLK-M',
          'colorName': 'Black',
          'colorHex': '#000000',
          'size': 'M',
          'stockQuantity': 4,
        },
      ],
    });
    mockService.products = [wishlistItem.toProduct()];
    addTearDown(() {
      mockService.products = previousProducts;
    });

    final cartRepo = _FakeCartRepo(sampleServerCart());
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: true),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo([wishlistItem]),
      cartRepository: cartRepo,
      promotionRepository: _FakePromoRepo(),
    );
    await deps.cartController.loadCart(refresh: true);
    await deps.wishlistController.loadWishlist(refresh: true);

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: MainNavScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // GlassFloatingNavBar shows badge count 1 for both Bag and Favorite
    final badgesInNav = find.descendant(
      of: find.byType(GlassFloatingNavBar),
      matching: find.text('1'),
    );
    expect(badgesInNav, findsNWidgets(2));

    // Pump standalone WishlistScreen and confirm MOVE TO BAG calls CartRepository.addItem
    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: WishlistScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('MOVE TO BAG'));
    await tester.pumpAndSettle();

    expect(cartRepo.addedVariantIds, ['var-uuid-m']);
  });
}
