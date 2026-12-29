import 'dart:async';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/controllers/wishlist_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _controller = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => _user == null ? null : 'fake-jwt';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _controller.stream;

  @override
  Future<bool> refreshSession() async => _user != null;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    _user = AuthSessionUser(id: 'uid-1', email: email, fullName: 'Dara');
    _controller.add(_user);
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
    _controller.add(null);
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
    ordersCount: 1,
    wishlistCount: 1,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

class _FakeWishlistRepo implements WishlistRepository {
  final List<WishlistItem> serverItems = [];
  bool failAdd = false;
  bool failRemove = false;

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async {
    if (page == 0 && serverItems.length > 1) {
      return PaginationResponse<WishlistItem>(
        statusCode: 200,
        message: 'OK',
        page: 1,
        size: 1,
        totalElements: serverItems.length,
        totalPages: 2,
        first: true,
        last: false,
        empty: false,
        hasNext: true,
        hasPrevious: false,
        payload: [serverItems.first],
      );
    }
    return PaginationResponse<WishlistItem>(
      statusCode: 200,
      message: 'OK',
      page: page + 1,
      size: size,
      totalElements: serverItems.length,
      totalPages: 1,
      first: page == 0,
      last: true,
      empty: serverItems.isEmpty,
      hasNext: false,
      hasPrevious: page > 0,
      payload: page == 1 && serverItems.length > 1
          ? serverItems.sublist(1)
          : List<WishlistItem>.from(serverItems),
    );
  }

  @override
  Future<WishlistItem> addToWishlist(int productId) async {
    if (failAdd) {
      throw const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Wishlist service unavailable',
      );
    }
    final created = WishlistItem(
      productId: productId,
      productUuid: 'uuid-$productId',
      title: 'Server Product $productId',
      brand: 'MA Atelier',
      basePrice: 120.0,
      originalPrice: 150.0,
      inStock: true,
      variants: const [
        ProductVariant(
          id: 'var-server-m',
          sku: 'SKU-M',
          colorName: 'Black',
          colorHex: '#000000',
          size: 'M',
          stockQuantity: 4,
        ),
      ],
    );
    serverItems.insert(0, created);
    return created;
  }

  @override
  Future<void> removeFromWishlist(int productId) async {
    if (failRemove) {
      throw const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Delete failed',
      );
    }
    serverItems.removeWhere((item) => item.productId == productId);
  }

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async {
    return WishlistCheckResult(
      productId: productId,
      inWishlist: serverItems.any((e) => e.productId == productId),
    );
  }
}

void main() {
  final sampleProduct = Product(
    id: 202,
    uuidId: 'uuid-202',
    title: 'Silk Trousers',
    brand: 'MA Atelier',
    category: 'women',
    subcategory: 'trousers',
    price: 120.0,
    originalPrice: 150.0,
    discountPercent: 20,
    rating: 4.9,
    reviewCount: 12,
    isNew: true,
    isFeatured: false,
    description: 'Silk trousers',
    material: 'Silk',
    care: 'Dry clean',
    colors: [ProductColor(name: 'Black', hex: '#000000')],
    sizes: ['M'],
    images: const [],
  );

  group('WishlistController', () {
    test('loads on sign-in, paginates with loadMore, and clears on sign-out', () async {
      final authRepo = _FakeAuthRepo();
      final auth = AuthController(
        authRepository: authRepo,
        userRepository: _FakeUserRepo(),
      );
      final wishlistRepo = _FakeWishlistRepo()
        ..serverItems.addAll([
          const WishlistItem(
            productId: 101,
            title: 'Wool Coat',
            brand: 'MA',
            basePrice: 280.0,
            originalPrice: 280.0,
            inStock: true,
          ),
          const WishlistItem(
            productId: 102,
            title: 'Cashmere Scarf',
            brand: 'MA',
            basePrice: 90.0,
            originalPrice: 90.0,
            inStock: true,
          ),
        ]);
      final controller = WishlistController(
        wishlistRepository: wishlistRepo,
        authController: auth,
      );

      await auth.signIn(email: 'dara@example.com', password: 'password123');
      await pumpEventQueue();

      expect(controller.hasLoaded, isTrue);
      expect(controller.items, hasLength(1));
      expect(controller.totalElements, 2);
      expect(controller.count, 2);
      expect(controller.hasNext, isTrue);

      await controller.loadMore();
      expect(controller.items, hasLength(2));
      expect(controller.hasNext, isFalse);

      await auth.signOut();
      expect(controller.items, isEmpty);
      expect(controller.count, 0);
      expect(controller.isFavorite(101), isFalse);
    });

    test('optimistic add/remove reconciles server variants and rolls back on failure', () async {
      final auth = AuthController(
        authRepository: _FakeAuthRepo(),
        userRepository: _FakeUserRepo(),
      );
      final wishlistRepo = _FakeWishlistRepo();
      final controller = WishlistController(
        wishlistRepository: wishlistRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      await auth.signIn(email: 'dara@example.com', password: 'password123');

      // Optimistic add succeeds and replaces item with server variant payload
      final added = await controller.toggleFavorite(sampleProduct);
      expect(added, isTrue);
      expect(controller.isFavorite(202), isTrue);
      expect(controller.items.single.variants.single.id, 'var-server-m');

      // Failed remove rolls back item
      wishlistRepo.failRemove = true;
      final removed = await controller.toggleFavorite(sampleProduct);
      expect(removed, isFalse);
      expect(controller.isFavorite(202), isTrue);
      expect(controller.items, hasLength(1));
      expect(controller.errorMessage, 'Delete failed');

      // Failed add rolls back item
      wishlistRepo.failRemove = false;
      await controller.removeProduct(202);
      expect(controller.isFavorite(202), isFalse);

      wishlistRepo.failAdd = true;
      final failedAdd = await controller.toggleFavorite(sampleProduct);
      expect(failedAdd, isFalse);
      expect(controller.isFavorite(202), isFalse);
      expect(controller.items, isEmpty);
      expect(controller.errorMessage, 'Wishlist service unavailable');
    });

    test('checkProductStatus reconciles remote favorite flag', () async {
      final auth = AuthController(
        authRepository: _FakeAuthRepo(),
        userRepository: _FakeUserRepo(),
      );
      final wishlistRepo = _FakeWishlistRepo()
        ..serverItems.add(
          const WishlistItem(
            productId: 505,
            title: 'Remote Item',
            brand: 'MA',
            basePrice: 100.0,
            originalPrice: 100.0,
            inStock: true,
          ),
        );
      final controller = WishlistController(
        wishlistRepository: wishlistRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );
      await auth.signIn(email: 'dara@example.com', password: 'password123');

      expect(await controller.checkProductStatus(505), isTrue);
      expect(controller.isFavorite(505), isTrue);
    });
  });
}
