import 'dart:async';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/controllers/cart_controller.dart';
import 'package:ecormmerce_ma/controllers/wishlist_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/promotion_validation.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/promotion_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => _user == null ? null : 'fake-jwt';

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
    wishlistCount: 0,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

class _FakeWishlistRepo implements WishlistRepository {
  int loadCalls = 0;

  @override
  Future<WishlistItem> addToWishlist(int productId) async => WishlistItem(
    productId: productId,
    title: 'Product',
    brand: 'MA',
    basePrice: 50.0,
    originalPrice: 50.0,
  );

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async =>
      WishlistCheckResult(productId: productId, inWishlist: false);

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async {
    loadCalls++;
    return PaginationResponse<WishlistItem>(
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

  @override
  Future<void> removeFromWishlist(int productId) async {}
}

class _FakeCartRepo implements CartRepository {
  CartModel serverCart;
  bool failNextUpdate = false;
  int? lastSentQuantity;

  _FakeCartRepo(this.serverCart);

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
    );
  }

  @override
  Future<CartModel> getCurrentCart() async => serverCart;

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async => serverCart;

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async {
    lastSentQuantity = quantity;
    if (failNextUpdate) {
      failNextUpdate = false;
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'Insufficient stock',
      );
    }
    final nextItems = serverCart.items.map((i) {
      if (i.id != cartItemId) return i;
      return i.copyWith(
        quantity: quantity ?? i.quantity,
        isSelected: selected ?? i.isSelected,
      );
    }).toList();
    serverCart = _recalculate(nextItems);
    return serverCart;
  }

  @override
  Future<CartModel> selectAll(bool selected) async {
    serverCart = _recalculate(
      serverCart.items.map((i) => i.copyWith(isSelected: selected)).toList(),
    );
    return serverCart;
  }

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async {
    serverCart = _recalculate(
      serverCart.items.where((i) => i.id != cartItemId).toList(),
    );
    return serverCart;
  }

  @override
  Future<CartModel> removeItem(String cartItemId) async {
    serverCart = _recalculate(
      serverCart.items.where((i) => i.id != cartItemId).toList(),
    );
    return serverCart;
  }

  @override
  Future<void> clearCart() async {
    serverCart = const CartModel.empty();
  }
}

class _FakePromoRepo implements PromotionRepository {
  double? lastSubtotal;

  @override
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  }) async {
    lastSubtotal = subtotal;
    if (code == 'VIP10') {
      return PromotionValidation(
        promotionId: 'promo-vip',
        code: 'VIP10',
        valid: true,
        discountType: 'PERCENTAGE',
        discountValue: 10.0,
        evaluatedSubtotal: subtotal,
        discountAmount: subtotal * 0.1,
        message: 'VIP10 applied',
      );
    }
    return PromotionValidation(
      code: code,
      valid: false,
      evaluatedSubtotal: subtotal,
      discountAmount: 0.0,
      message: 'Code not eligible',
    );
  }
}

void main() {
  CartModel buildInitialCart() {
    return CartModel(
      items: [
        CartItem(
          id: 'ci-1',
          productId: 101,
          variantId: 'var-1',
          sku: 'COAT-M',
          title: 'Wool Coat',
          brand: 'MA',
          price: 80.0,
          originalPrice: 100.0,
          color: 'Black',
          size: 'M',
          quantity: 1,
          availableStock: 3,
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
    );
  }

  group('CartController', () {
    test('auto-loads on sign-in, caps quantity to availableStock, and clears on sign-out', () async {
      final auth = AuthController(
        authRepository: _FakeAuthRepo(),
        userRepository: _FakeUserRepo(),
      );
      final cartRepo = _FakeCartRepo(buildInitialCart());
      final promoRepo = _FakePromoRepo();
      final controller = CartController(
        cartRepository: cartRepo,
        promotionRepository: promoRepo,
        authController: auth,
      );

      await auth.signIn(email: 'dara@example.com', password: 'password123');
      await pumpEventQueue();

      expect(controller.items, hasLength(1));
      expect(controller.estimatedShippingFee, 2.50);

      // Quantity above availableStock (3) is capped to 3
      final ok = await controller.updateItemQuantity('ci-1', 10);
      expect(ok, isTrue);
      expect(cartRepo.lastSentQuantity, 3);
      expect(controller.estimatedSubtotal, 240.0);
      expect(controller.estimatedShippingFee, 0.0); // >= 100 threshold

      await auth.signOut();
      expect(controller.items, isEmpty);
      expect(controller.totalQuantity, 0);
    });

    test('validates promo, checks it again when subtotal changes, and rolls back on failure', () async {
      final auth = AuthController(
        authRepository: _FakeAuthRepo(),
        userRepository: _FakeUserRepo(),
      );
      final cartRepo = _FakeCartRepo(buildInitialCart());
      final promoRepo = _FakePromoRepo();
      final wishlistRepo = _FakeWishlistRepo();
      final wishlistController = WishlistController(
        wishlistRepository: wishlistRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );
      final controller = CartController(
        cartRepository: cartRepo,
        promotionRepository: promoRepo,
        authController: auth,
        wishlistController: wishlistController,
        autoLoadOnAuth: false,
      );

      await auth.signIn(email: 'dara@example.com', password: 'password123');
      await controller.loadCart(refresh: true);

      // Invalid promo surfaces message
      await controller.validatePromo('BADCODE');
      expect(controller.appliedPromo, isNull);
      expect(controller.isPromoError, isTrue);
      expect(controller.promoFeedbackMessage, 'Code not eligible');

      // Valid promo updates discount & total
      await controller.validatePromo('vip10');
      expect(promoRepo.lastSubtotal, 80.0);
      expect(controller.appliedPromo?.code, 'VIP10');
      expect(controller.discountAmount, 8.0);
      expect(controller.estimatedTotal, 74.5); // 80 + 2.5 - 8

      // Rollback preserves previous quantity & promo on failure
      cartRepo.failNextUpdate = true;
      final failed = await controller.updateItemQuantity('ci-1', 2);
      expect(failed, isFalse);
      expect(controller.errorMessage, 'Insufficient stock');
      expect(controller.items.single.quantity, 1);
      expect(controller.appliedPromo?.code, 'VIP10');

      // Successful quantity change changes the subtotal, so the promo is checked again
      await controller.updateItemQuantity('ci-1', 2);
      expect(controller.estimatedSubtotal, 160.0);
      await pumpEventQueue();
      expect(promoRepo.lastSubtotal, 160.0);
      expect(controller.appliedPromo?.code, 'VIP10');

      // moveItemToWishlist updates cart and triggers wishlist refresh
      final beforeLoadCalls = wishlistRepo.loadCalls;
      final moved = await controller.moveItemToWishlist('ci-1');
      expect(moved, isTrue);
      expect(controller.items, isEmpty);
      expect(wishlistRepo.loadCalls, greaterThan(beforeLoadCalls));
    });
  });
}
