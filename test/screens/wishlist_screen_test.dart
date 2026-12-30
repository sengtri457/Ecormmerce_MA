import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:ecormmerce_ma/widgets/product_card.dart';
import 'package:flutter/cupertino.dart';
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
  Future<AuthSessionUser?> signInWithGoogle() async => null;

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _ctrl.add(null);
  }
}

class _FakeUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: 'uid-1',
    fullName: 'Dara',
    email: 'dara@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 0,
    wishlistCount: 1,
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
  Future<List<String>> getAvailableColors() async => const [];

  @override
  Future<List<String>> getAvailableSizes() async => const ['S', 'M', 'L'];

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

  _FakeWishlistRepo(this.items);

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async {
    return PaginationResponse<WishlistItem>(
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
  }

  @override
  Future<WishlistItem> addToWishlist(int productId) async => items.firstWhere(
    (e) => e.productId == productId,
    orElse: () => WishlistItem(
      productId: productId,
      title: 'Added Item',
      brand: 'MA',
      basePrice: 100.0,
      originalPrice: 100.0,
      inStock: true,
    ),
  );

  @override
  Future<void> removeFromWishlist(int productId) async {
    items.removeWhere((e) => e.productId == productId);
  }

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async =>
      WishlistCheckResult(
        productId: productId,
        inWishlist: items.any((e) => e.productId == productId),
      );
}

void main() {
  final variantItem = WishlistItem.fromJson({
    'productId': 101,
    'productUuid': 'uuid-101',
    'title': 'Atelier Cashmere Overcoat',
    'brand': 'MA Atelier',
    'basePrice': 296.0,
    'originalPrice': 370.0,
    'discountPercent': 20,
    'rating': 4.9,
    'reviewCount': 12,
    'inStock': true,
    'variants': [
      {
        'id': 'var-s-uuid',
        'sku': 'COAT-BLK-S',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'S',
        'stockQuantity': 2,
        'priceOverride': null,
      },
      {
        'id': 'var-m-uuid',
        'sku': 'COAT-BLK-M',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'M',
        'stockQuantity': 4,
        'priceOverride': 310.0,
      },
      {
        'id': 'var-l-oos',
        'sku': 'COAT-BLK-L',
        'colorName': 'Black',
        'colorHex': '#000000',
        'size': 'L',
        'stockQuantity': 0,
        'priceOverride': null,
      },
    ],
  });

  testWidgets('WishlistScreen shows sign-in prompt for guests and opens SignInScreen', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: false),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo([variantItem]),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: WishlistScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in to view your wishlist'), findsOneWidget);
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
  });

  testWidgets('WishlistScreen resolves variantId UUID on Move to Bag and rejects OOS variant', (
    tester,
  ) async {
    final addedVariantIds = <String>[];
    final cartRepo = _RecordingCartRepo(addedVariantIds);
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: true),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo([variantItem]),
      cartRepository: cartRepo,
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: WishlistScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Atelier Cashmere Overcoat'), findsOneWidget);
    expect(find.text('Only 2 left'), findsNothing);

    // Open SizePickerBottomSheet and scroll to 'M' (index 1, priceOverride 310)
    await tester.tap(find.text('Choose size'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -44));
    await tester.pumpAndSettle();
    expect(find.text('Only 4 left'), findsOneWidget);
    await tester.tap(find.text('Select size'));
    await tester.pumpAndSettle();

    expect(find.text('Size M'), findsOneWidget);
    expect(find.text('\$310.00'), findsOneWidget);

    // Move to bag with real variant UUID
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();

    expect(addedVariantIds, ['var-m-uuid']);
    expect(deps.cartController.totalQuantity, 1);

    // Switch to out-of-stock 'L' variant and verify move-to-bag blocks addition
    await tester.tap(find.text('Size M'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CupertinoPicker), const Offset(0, -44));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select size'));
    await tester.pumpAndSettle();

    expect(find.text('Out of stock'), findsOneWidget);
    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();

    expect(
      find.text('Selected size/color is currently out of stock.'),
      findsOneWidget,
    );
    expect(addedVariantIds, ['var-m-uuid']);

    // Remove item and verify empty state
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Your wishlist is empty'), findsOneWidget);
  });

  testWidgets('MainNavScreen binds GlassFloatingNavBar badge to live WishlistController count', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: true),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo([variantItem]),
    );
    await deps.wishlistController.loadWishlist(refresh: true);

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(home: MainNavScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final badgeInNav = find.descendant(
      of: find.byType(GlassFloatingNavBar),
      matching: find.text('1'),
    );
    expect(badgeInNav, findsOneWidget);

    await deps.authController.signOut();
    await tester.pump();
    expect(badgeInNav, findsNothing);
  });

  testWidgets('Guest tapping favorite on ProductCard opens SignInScreen', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _TestAuthRepo(signedIn: false),
      userRepository: _FakeUserRepo(),
      storefrontRepository: _FakeStorefrontRepo(),
      catalogRepository: _FakeCatalogRepo(),
      wishlistRepository: _FakeWishlistRepo(const []),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 340,
              child: ProductCard(product: variantItem.toProduct()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.favorite_border));
    await tester.pumpAndSettle();
    expect(find.byType(SignInScreen), findsOneWidget);
  });
}

class _RecordingCartRepo implements CartRepository {
  final List<String> addedVariantIds;

  _RecordingCartRepo(this.addedVariantIds);

  CartModel _model() => CartModel(
    items: addedVariantIds
        .map(
          (id) => CartItem(
            id: 'ci-$id',
            productId: 101,
            variantId: id,
            title: 'Atelier Cashmere Overcoat',
            brand: 'MA Atelier',
            price: 310.0,
            originalPrice: 370.0,
            color: 'Black',
            size: 'M',
            quantity: 1,
            imageUrl: '',
          ),
        )
        .toList(),
    totalLineItems: addedVariantIds.length,
    totalQuantity: addedVariantIds.length,
    selectedQuantity: addedVariantIds.length,
    estimatedSubtotal: addedVariantIds.length * 310.0,
    estimatedShippingFee: 0.0,
    freeShippingThreshold: 100.0,
    estimatedTotal: addedVariantIds.length * 310.0,
  );

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async {
    addedVariantIds.add(variantId);
    return _model();
  }

  @override
  Future<void> clearCart() async => addedVariantIds.clear();

  @override
  Future<CartModel> getCurrentCart() async => _model();

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async => _model();

  @override
  Future<CartModel> removeItem(String cartItemId) async => _model();

  @override
  Future<CartModel> selectAll(bool selected) async => _model();

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async => _model();
}
