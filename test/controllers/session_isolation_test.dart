import 'dart:async';

import 'package:ecormmerce_ma/controllers/address_controller.dart';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/controllers/cart_controller.dart';
import 'package:ecormmerce_ma/controllers/wishlist_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/promotion_validation.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/address_repository.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/promotion_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/repositories/wishlist_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _ControllableAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  void emitUser(AuthSessionUser? user) {
    _user = user;
    _ctrl.add(user);
  }

  @override
  String? get currentAccessToken => _user == null ? null : 'jwt-${_user!.id}';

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
    final user = AuthSessionUser(id: 'user-a', email: email);
    emitUser(user);
    return user;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<AuthSessionUser?> signInWithGoogle() async => null;

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    emitUser(null);
  }
}

class _StubUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: 'user',
    fullName: 'Test User',
    email: 'test@example.com',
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

/// Answers each profile request when the test says so.
class _ControllableUserRepo extends _StubUserRepo {
  final requests = <Completer<UserProfile>>[];

  @override
  Future<UserProfile> getCurrentUserProfile() {
    requests.add(Completer());
    return requests.last.future;
  }
}

UserProfile _profile(String id) => UserProfile(
  id: id,
  fullName: id,
  email: '$id@example.com',
  avatarUrl: '',
  tier: 'Member',
  ordersCount: 0,
  wishlistCount: 0,
);

class _ControllableCartRepo implements CartRepository {
  CartModel current;
  Completer<CartModel>? nextRemoveCompleter;

  _ControllableCartRepo(this.current);

  @override
  Future<CartModel> getCurrentCart() async => current;

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async => current;

  @override
  Future<void> clearCart() async {
    current = const CartModel.empty();
  }

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async => current;

  @override
  Future<CartModel> removeItem(String cartItemId) {
    if (nextRemoveCompleter != null) {
      final c = nextRemoveCompleter!;
      nextRemoveCompleter = null;
      return c.future;
    }
    return Future.value(const CartModel.empty());
  }

  @override
  Future<CartModel> selectAll(bool selected) async => current;

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async => current;
}

class _ControllablePromoRepo implements PromotionRepository {
  Completer<PromotionValidation>? nextCompleter;

  @override
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  }) {
    if (nextCompleter != null) {
      final c = nextCompleter!;
      nextCompleter = null;
      return c.future;
    }
    return Future.value(
      PromotionValidation(
        code: code,
        valid: true,
        evaluatedSubtotal: subtotal,
        discountAmount: 10,
        message: 'Applied',
      ),
    );
  }
}

class _ControllableWishlistRepo implements WishlistRepository {
  PaginationResponse<WishlistItem> page;
  Completer<void>? nextRemoveCompleter;

  _ControllableWishlistRepo(this.page);

  @override
  Future<WishlistItem> addToWishlist(int productId) =>
      throw UnimplementedError();

  @override
  Future<WishlistCheckResult> checkWishlist(int productId) async =>
      WishlistCheckResult(productId: productId, inWishlist: false);

  @override
  Future<PaginationResponse<WishlistItem>> getWishlist({
    int page = 0,
    int size = 20,
  }) async => this.page;

  @override
  Future<void> removeFromWishlist(int productId) {
    if (nextRemoveCompleter != null) {
      final c = nextRemoveCompleter!;
      nextRemoveCompleter = null;
      return c.future;
    }
    return Future.value();
  }
}

class _ControllableAddressRepo implements AddressRepository {
  List<UserAddress> addresses;
  Completer<void>? nextSetDefaultCompleter;

  _ControllableAddressRepo(this.addresses);

  @override
  Future<UserAddress> createAddress(UserAddress address) =>
      throw UnimplementedError();

  @override
  Future<void> deleteAddress(String addressId) async {}

  @override
  Future<UserAddress> getAddressById(String addressId) =>
      throw UnimplementedError();

  @override
  Future<List<UserAddress>> getAddresses() async => addresses;

  @override
  Future<void> setDefaultAddress(String addressId) {
    if (nextSetDefaultCompleter != null) {
      final c = nextSetDefaultCompleter!;
      nextSetDefaultCompleter = null;
      return c.future;
    }
    return Future.value();
  }

  @override
  Future<UserAddress> updateAddress(String addressId, UserAddress address) =>
      throw UnimplementedError();
}

CartModel _sampleCart() => CartModel(
  items: [
    CartItem(
      id: 'ci-1',
      productId: 101,
      variantId: 'var-1',
      title: 'Wool Coat',
      brand: 'MA',
      price: 100.0,
      originalPrice: 100.0,
      lineTotal: 100.0,
      color: 'Black',
      size: 'M',
      quantity: 1,
      availableStock: 5,
      imageUrl: '',
    ),
  ],
  totalLineItems: 1,
  totalQuantity: 1,
  selectedQuantity: 1,
  estimatedSubtotal: 100.0,
  estimatedShippingFee: 0.0,
  freeShippingThreshold: 100.0,
  estimatedTotal: 100.0,
);

void main() {
  group('AuthController session isolation', () {
    late _ControllableAuthRepo authRepo;
    late _ControllableUserRepo userRepo;
    late AuthController auth;

    setUp(() async {
      authRepo = _ControllableAuthRepo();
      userRepo = _ControllableUserRepo();
      auth = AuthController(authRepository: authRepo, userRepository: userRepo);
      for (final id in ['user-a', 'user-b']) {
        authRepo.emitUser(AuthSessionUser(id: id, email: '$id@example.com'));
        await pumpEventQueue();
      }
      expect(userRepo.requests, hasLength(2));
    });

    tearDown(() => auth.dispose());

    test('a late profile of User A does not replace User B', () async {
      userRepo.requests[1].complete(_profile('user-b'));
      await pumpEventQueue();
      userRepo.requests[0].complete(_profile('user-a'));
      await pumpEventQueue();
      expect(auth.userProfile?.id, 'user-b');
    });

    test('a late failure for User A shows User B no error', () async {
      userRepo.requests[0].completeError(Exception('offline'));
      await pumpEventQueue();
      expect(auth.userProfile, isNull);
      expect(auth.errorMessage, isNull);
    });

    test('a late update by User A does not replace User B', () async {
      userRepo.requests[1].complete(_profile('user-b'));
      await pumpEventQueue();
      final updating = auth.updateProfile(fullName: 'B');
      authRepo.emitUser(
        const AuthSessionUser(id: 'user-c', email: 'c@example.com'),
      );
      await pumpEventQueue();
      userRepo.requests[2].complete(_profile('user-b'));
      expect(await updating, isFalse);
      expect(auth.userProfile, isNull);
    });
  });

  group('CartController session isolation & CartItem.copyWith', () {
    test('sign-out during failing removeItem does not roll back User A cart', () async {
      final authRepo = _ControllableAuthRepo();
      final auth = AuthController(
        authRepository: authRepo,
        userRepository: _StubUserRepo(),
      );
      final cartRepo = _ControllableCartRepo(_sampleCart());
      final promoRepo = _ControllablePromoRepo();
      final cart = CartController(
        cartRepository: cartRepo,
        promotionRepository: promoRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      await auth.signIn(email: 'a@example.com', password: 'pw');
      await cart.loadCart(refresh: true);
      expect(cart.items, hasLength(1));

      final removeCompleter = Completer<CartModel>();
      cartRepo.nextRemoveCompleter = removeCompleter;
      final removing = cart.removeItem('ci-1');

      await auth.signOut();
      expect(cart.items, isEmpty);

      // Failing server response arrives after sign-out -> must NOT restore User A's cart.
      removeCompleter.completeError(
        const ApiException(statusCode: 500, errorCode: 'ERR', message: 'boom'),
      );
      expect(await removing, isFalse);
      expect(cart.items, isEmpty);
      expect(cart.errorMessage, isNull);

      cart.dispose();
      auth.dispose();
    });

    test('direct User A -> User B switch clears User A cart and promo immediately', () async {
      final authRepo = _ControllableAuthRepo();
      final auth = AuthController(
        authRepository: authRepo,
        userRepository: _StubUserRepo(),
      );
      final cartRepo = _ControllableCartRepo(_sampleCart());
      final promoRepo = _ControllablePromoRepo();
      final cart = CartController(
        cartRepository: cartRepo,
        promotionRepository: promoRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      authRepo.emitUser(const AuthSessionUser(id: 'user-a', email: 'a@ex.com'));
      await pumpEventQueue();
      await cart.loadCart(refresh: true);
      await cart.validatePromo('VIP10');
      expect(cart.items, hasLength(1));
      expect(cart.appliedPromo?.code, 'VIP10');

      authRepo.emitUser(const AuthSessionUser(id: 'user-b', email: 'b@ex.com'));
      await pumpEventQueue();

      expect(cart.items, isEmpty);
      expect(cart.appliedPromo, isNull);
      expect(cart.hasLoaded, isFalse);

      cart.dispose();
      auth.dispose();
    });

    test('validatePromo completing after sign-out is discarded', () async {
      final authRepo = _ControllableAuthRepo();
      final auth = AuthController(
        authRepository: authRepo,
        userRepository: _StubUserRepo(),
      );
      final cartRepo = _ControllableCartRepo(_sampleCart());
      final promoRepo = _ControllablePromoRepo();
      final cart = CartController(
        cartRepository: cartRepo,
        promotionRepository: promoRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      await auth.signIn(email: 'a@example.com', password: 'pw');
      await cart.loadCart(refresh: true);

      final completer = Completer<PromotionValidation>();
      promoRepo.nextCompleter = completer;
      final validating = cart.validatePromo('VIP10');

      await auth.signOut();
      completer.complete(
        const PromotionValidation(
          code: 'VIP10',
          valid: true,
          evaluatedSubtotal: 100,
          discountAmount: 10,
          message: 'Applied',
        ),
      );
      expect(await validating, isNull);
      expect(cart.appliedPromo, isNull);
      expect(cart.promoFeedbackMessage, isNull);

      cart.dispose();
      auth.dispose();
    });

    test('CartItem.copyWith recomputes lineTotal when quantity or price changes', () {
      final item = CartItem(
        id: 'ci-1',
        productId: 101,
        title: 'Wool Coat',
        brand: 'MA',
        price: 80.0,
        originalPrice: 100.0,
        lineTotal: 80.0,
        color: 'Black',
        size: 'M',
        quantity: 1,
        imageUrl: '',
      );

      expect(item.lineTotal, 80.0);
      expect(item.copyWith(quantity: 3).lineTotal, 240.0);
      expect(item.copyWith(price: 50.0).lineTotal, 50.0);
      expect(item.copyWith(isSelected: false).lineTotal, 80.0);
    });
  });

  group('WishlistController & AddressController session isolation', () {
    test('WishlistController clears on user switch and skips rollback after sign-out', () async {
      final authRepo = _ControllableAuthRepo();
      final auth = AuthController(
        authRepository: authRepo,
        userRepository: _StubUserRepo(),
      );
      final wishRepo = _ControllableWishlistRepo(
        PaginationResponse<WishlistItem>(
          statusCode: 200,
          message: 'OK',
          page: 1,
          size: 20,
          totalElements: 1,
          totalPages: 1,
          first: true,
          last: true,
          empty: false,
          hasNext: false,
          hasPrevious: false,
          payload: [
            WishlistItem(
              productId: 101,
              title: 'Wool Coat',
              brand: 'MA',
              basePrice: 120,
              originalPrice: 120,
            ),
          ],
        ),
      );
      final wishlist = WishlistController(
        wishlistRepository: wishRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      authRepo.emitUser(const AuthSessionUser(id: 'user-a', email: 'a@ex.com'));
      await pumpEventQueue();
      await wishlist.loadWishlist(refresh: true);
      expect(wishlist.items, hasLength(1));

      // Direct switch clears immediately
      authRepo.emitUser(const AuthSessionUser(id: 'user-b', email: 'b@ex.com'));
      await pumpEventQueue();
      expect(wishlist.items, isEmpty);
      expect(wishlist.hasLoaded, isFalse);

      // Failing remove after sign-out must NOT restore item
      await wishlist.loadWishlist(refresh: true);
      expect(wishlist.items, hasLength(1));
      final removeCompleter = Completer<void>();
      wishRepo.nextRemoveCompleter = removeCompleter;
      final removing = wishlist.removeProduct(101);

      await auth.signOut();
      removeCompleter.completeError(
        const ApiException(statusCode: 500, errorCode: 'ERR', message: 'boom'),
      );
      expect(await removing, isFalse);
      expect(wishlist.items, isEmpty);
      expect(wishlist.errorMessage, isNull);

      wishlist.dispose();
      auth.dispose();
    });

    test('AddressController clears on user switch and skips rollback after sign-out', () async {
      final authRepo = _ControllableAuthRepo();
      final auth = AuthController(
        authRepository: authRepo,
        userRepository: _StubUserRepo(),
      );
      final addrRepo = _ControllableAddressRepo([
        UserAddress(
          id: 'addr-1',
          label: 'Home',
          recipientName: 'Alice',
          phone: '+85512345678',
          street: 'St 1',
          city: 'Phnom Penh',
          country: 'Cambodia',
          isDefault: true,
        ),
        UserAddress(
          id: 'addr-2',
          label: 'Work',
          recipientName: 'Alice',
          phone: '+85512345678',
          street: 'St 2',
          city: 'Phnom Penh',
          country: 'Cambodia',
          isDefault: false,
        ),
      ]);
      final addresses = AddressController(
        addressRepository: addrRepo,
        authController: auth,
        autoLoadOnAuth: false,
      );

      authRepo.emitUser(const AuthSessionUser(id: 'user-a', email: 'a@ex.com'));
      await pumpEventQueue();
      await addresses.loadAddresses(refresh: true);
      expect(addresses.addresses, hasLength(2));

      // Direct switch clears immediately
      authRepo.emitUser(const AuthSessionUser(id: 'user-b', email: 'b@ex.com'));
      await pumpEventQueue();
      expect(addresses.addresses, isEmpty);
      expect(addresses.hasLoaded, isFalse);

      // Failing setDefault after sign-out must NOT restore addresses
      await addresses.loadAddresses(refresh: true);
      final completer = Completer<void>();
      addrRepo.nextSetDefaultCompleter = completer;
      final setting = addresses.setDefaultAddress('addr-2');

      await auth.signOut();
      completer.completeError(
        const ApiException(statusCode: 500, errorCode: 'ERR', message: 'boom'),
      );
      expect(await setting, isFalse);
      expect(addresses.addresses, isEmpty);
      expect(addresses.errorMessage, isNull);

      addresses.dispose();
      auth.dispose();
    });
  });
}
