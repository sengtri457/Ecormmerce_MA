import 'dart:async';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/address_repository.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/checkout_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInAuthRepo implements AuthRepository {
  final _user = const AuthSessionUser(id: 'uid-1', email: 'dara@example.com');
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => 'jwt-token';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _ctrl.stream;

  @override
  Future<bool> refreshSession() async => true;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async => _user;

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
  Future<void> signOut() async {}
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

class _FakeAddressRepo implements AddressRepository {
  final List<UserAddress> store = [
    UserAddress(
      id: 'addr-home',
      label: 'Home',
      recipientName: 'Sok Dara',
      phone: '+85512345678',
      street: 'Street 271',
      city: 'Phnom Penh',
      country: 'Cambodia',
      postalCode: '12000',
      isDefault: true,
    ),
  ];

  @override
  Future<List<UserAddress>> getAddresses() async => store;

  @override
  Future<UserAddress> getAddressById(String addressId) async => store.first;

  @override
  Future<UserAddress> createAddress(UserAddress address) async => address;

  @override
  Future<UserAddress> updateAddress(String id, UserAddress address) async =>
      address;

  @override
  Future<void> setDefaultAddress(String addressId) async {}

  @override
  Future<void> deleteAddress(String addressId) async {}
}

class _FakeCartRepo implements CartRepository {
  int loadCalls = 0;

  @override
  Future<CartModel> getCurrentCart() async {
    loadCalls++;
    return const CartModel.empty();
  }

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async => const CartModel.empty();

  @override
  Future<void> clearCart() async {}

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async =>
      const CartModel.empty();

  @override
  Future<CartModel> removeItem(String cartItemId) async =>
      const CartModel.empty();

  @override
  Future<CartModel> selectAll(bool selected) async => const CartModel.empty();

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async => const CartModel.empty();
}

class _FakeCheckoutRepo implements CheckoutRepository {
  int previewCalls = 0;
  final List<String> placedKeys = [];
  bool failNextPlaceOrderConflict = false;

  @override
  Future<CheckoutPreview> previewCheckout({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  }) async {
    previewCalls++;
    return CheckoutPreview(
      items: const [
        CheckoutItemSnapshot(
          variantId: 'var-1',
          productId: 101,
          sku: 'COAT-M',
          title: 'Atelier Wool Coat',
          brand: 'MA Atelier',
          colorName: 'Black',
          size: 'M',
          unitPrice: 120.0,
          quantity: 1,
          lineTotal: 120.0,
        ),
      ],
      totalQuantity: 1,
      subtotal: 120.0,
      shippingFee: 0.0,
      discountAmount: promoCode == 'VIP10' ? 12.0 : 0.0,
      totalAmount: promoCode == 'VIP10' ? 108.0 : 120.0,
      appliedPromoCode: promoCode == 'VIP10' ? 'VIP10' : null,
      estimatedShipDate: '2026-12-22',
      refundWindowDays: 7,
    );
  }

  @override
  Future<CheckoutOrder> placeOrder({
    required String shippingAddressId,
    required String idempotencyKey,
    String? promoCode,
    String? notes,
    String? paymentMethod,
  }) async {
    placedKeys.add(idempotencyKey);
    if (failNextPlaceOrderConflict) {
      failNextPlaceOrderConflict = false;
      throw const ApiException(
        statusCode: 409,
        errorCode: 'CONFLICT',
        message: 'Insufficient stock for Atelier Wool Coat.',
      );
    }
    return const CheckoutOrder(
      orderId: 'ord-1',
      orderNumber: 'MA-20261219-001',
      status: 'PENDING_PAYMENT',
      subtotal: 120.0,
      shippingFee: 0.0,
      discountAmount: 12.0,
      totalAmount: 108.0,
      estimatedShipDate: '2026-12-22',
      refundWindowDays: 7,
    );
  }
}

void main() {
  testWidgets('CheckoutScreen loads preview, handles 409 conflict retry with same key, and navigates to KhqrPaymentScreen', (
    tester,
  ) async {
    final cartRepo = _FakeCartRepo();
    final checkoutRepo = _FakeCheckoutRepo()..failNextPlaceOrderConflict = true;
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      authRepository: _SignedInAuthRepo(),
      userRepository: _FakeUserRepo(),
      addressRepository: _FakeAddressRepo(),
      cartRepository: cartRepo,
      checkoutRepository: checkoutRepo,
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(
          home: CheckoutScreen(initialPromoCode: 'VIP10'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(checkoutRepo.previewCalls, 1);
    expect(find.text('Order summary'), findsOneWidget);
    expect(find.text('Dec 22, 2026'), findsOneWidget);
    expect(find.textContaining('Refund window: 7 days'), findsOneWidget);
    expect(find.text('Promo (VIP10)'), findsOneWidget);
    expect(find.text('Place order · \$108.00'), findsOneWidget);

    // First attempt returns 409 Conflict
    await tester.ensureVisible(find.text('Place order · \$108.00'));
    await tester.tap(find.text('Place order · \$108.00'));
    await tester.pumpAndSettle();

    expect(
      find.text('Insufficient stock for Atelier Wool Coat.'),
      findsWidgets,
    );
    expect(checkoutRepo.placedKeys, hasLength(1));

    // Dismiss snackbar and retry with identical inputs -> exact same Idempotency-Key
    ScaffoldMessenger.of(
      tester.element(find.byType(CheckoutScreen)),
    ).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Place order · \$108.00'));
    await tester.tap(find.text('Place order · \$108.00'));
    await tester.pumpAndSettle();

    expect(checkoutRepo.placedKeys, hasLength(2));
    expect(checkoutRepo.placedKeys[0], checkoutRepo.placedKeys[1]);
    expect(cartRepo.loadCalls, greaterThanOrEqualTo(1));
    expect(find.byType(KhqrPaymentScreen), findsOneWidget);
    expect(find.text('Order MA-20261219-001'), findsOneWidget);
    expect(find.text('Dec 22, 2026'), findsOneWidget);
  });
}
