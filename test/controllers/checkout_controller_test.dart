import 'dart:async';
import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/controllers/cart_controller.dart';
import 'package:ecormmerce_ma/controllers/checkout_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/core/network/idempotency.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/promotion_validation.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/checkout_repository.dart';
import 'package:ecormmerce_ma/repositories/promotion_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _SequentialIdempotency extends IdempotencyKeyGenerator {
  int _counter = 0;

  @override
  String nextKey() => 'key-${++_counter}';
}

class _FakeAuthRepo implements AuthRepository {
  final _user = const AuthSessionUser(id: 'uid-1', email: 'dara@example.com');
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  @override
  String? get currentAccessToken => 'fake-jwt';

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

class _FakePromoRepo implements PromotionRepository {
  @override
  Future<PromotionValidation> validatePromotion({
    required String code,
    required double subtotal,
  }) async => PromotionValidation(code: code, valid: false);
}

class _FakeCheckoutRepo implements CheckoutRepository {
  final List<String> capturedKeys = [];
  final List<String?> capturedMethods = [];
  List<PaymentMethodOption> paymentMethods = const [];
  ApiException? nextPlaceOrderError;

  @override
  Future<CheckoutPreview> previewCheckout({
    required String shippingAddressId,
    String? promoCode,
    String? notes,
  }) async => CheckoutPreview(
    items: const [],
    availablePaymentMethods: paymentMethods,
    totalQuantity: 1,
    subtotal: 120.0,
    shippingFee: 0.0,
    discountAmount: 20.0,
    totalAmount: 100.0,
    appliedPromoCode: 'FIRST20',
    estimatedShipDate: '2026-12-22',
    refundWindowDays: 7,
  );

  @override
  Future<CheckoutOrder> placeOrder({
    required String shippingAddressId,
    required String idempotencyKey,
    String? promoCode,
    String? notes,
    String? paymentMethod,
  }) async {
    capturedKeys.add(idempotencyKey);
    capturedMethods.add(paymentMethod);
    if (nextPlaceOrderError != null) {
      final err = nextPlaceOrderError!;
      nextPlaceOrderError = null;
      throw err;
    }
    return const CheckoutOrder(
      orderId: 'ord-1',
      orderNumber: 'MA-20261219-001',
      status: 'PENDING_PAYMENT',
      subtotal: 120.0,
      shippingFee: 0.0,
      discountAmount: 20.0,
      totalAmount: 100.0,
      estimatedShipDate: '2026-12-22',
      refundWindowDays: 7,
    );
  }
}

void main() {
  group('CheckoutController', () {
    test(
      'reuses Idempotency-Key on retry for identical inputs and regenerates on input change or new checkout',
      () async {
        final auth = AuthController(
          authRepository: _FakeAuthRepo(),
          userRepository: _FakeUserRepo(),
        );
        final cartRepo = _FakeCartRepo();
        final cartController = CartController(
          cartRepository: cartRepo,
          promotionRepository: _FakePromoRepo(),
          authController: auth,
          autoLoadOnAuth: false,
        );
        final checkoutRepo = _FakeCheckoutRepo();
        final controller = CheckoutController(
          checkoutRepository: checkoutRepo,
          idempotency: _SequentialIdempotency(),
          cartController: cartController,
        );

        // 1. First attempt fails with network error -> key-1
        checkoutRepo.nextPlaceOrderError = const ApiException(
          statusCode: 0,
          errorCode: 'NETWORK_ERROR',
          message: 'Connection timed out',
        );
        final failed = await controller.placeOrder(
          shippingAddressId: 'addr-1',
          promoCode: 'FIRST20',
          notes: 'Leave at desk',
        );
        expect(failed, isNull);
        expect(checkoutRepo.capturedKeys.last, 'key-1');
        expect(cartRepo.loadCalls, 0);

        // 2. Retry with identical inputs -> REUSES key-1
        checkoutRepo.nextPlaceOrderError = const ApiException(
          statusCode: 409,
          errorCode: 'CONFLICT',
          message: 'Insufficient stock',
        );
        final conflict = await controller.placeOrder(
          shippingAddressId: 'addr-1',
          promoCode: ' first20 ',
          notes: 'Leave at desk',
        );
        expect(conflict, isNull);
        expect(controller.isConflictError, isTrue);
        expect(checkoutRepo.capturedKeys.last, 'key-1');
        // The bag is fetched again because its stock was out of date.
        expect(cartRepo.loadCalls, 1);

        // 3. Input changes -> REGENERATES key-2
        final ok = await controller.placeOrder(
          shippingAddressId: 'addr-2',
          promoCode: 'FIRST20',
          notes: 'Leave at desk',
        );
        expect(ok, isNotNull);
        expect(checkoutRepo.capturedKeys.last, 'key-2');
        expect(cartRepo.loadCalls, 2);

        // 4. Subsequent checkout after success -> fresh key-3
        await controller.placeOrder(
          shippingAddressId: 'addr-2',
          promoCode: 'FIRST20',
          notes: 'Leave at desk',
        );
        expect(checkoutRepo.capturedKeys.last, 'key-3');
      },
    );

    group('payment method', () {
      const khqr = PaymentMethodOption(
        method: PaymentMethod.bakongKhqr,
        isDefault: true,
      );
      const khqrOff = PaymentMethodOption(
        method: PaymentMethod.bakongKhqr,
        enabled: false,
      );
      const cash = PaymentMethodOption(method: PaymentMethod.cashOnDelivery);
      const timeout = ApiException(
        statusCode: 0,
        errorCode: 'NETWORK_ERROR',
        message: 'Connection timed out',
      );
      const unavailable = ApiException(
        statusCode: 409,
        errorCode: 'PAYMENT_METHOD_UNAVAILABLE',
        message: 'Bakong KHQR is unavailable.',
      );

      late _FakeCheckoutRepo repo;
      late CheckoutController controller;

      setUp(() {
        repo = _FakeCheckoutRepo()..paymentMethods = const [khqr, cash];
        controller = CheckoutController(
          checkoutRepository: repo,
          idempotency: _SequentialIdempotency(),
        );
      });

      Future<void> fail(ApiException error) async {
        repo.nextPlaceOrderError = error;
        expect(await controller.placeOrder(shippingAddressId: 'a'), isNull);
      }

      test('the same method keeps the key, another gets a new one', () async {
        await controller.loadPreview(shippingAddressId: 'a');
        await fail(timeout);
        await controller.loadPreview(shippingAddressId: 'a');
        await fail(timeout);
        expect(repo.capturedKeys, ['key-1', 'key-1']);

        controller.selectPaymentMethod(PaymentMethod.cashOnDelivery);
        expect(controller.placeOrderError, isNull);
        await controller.placeOrder(shippingAddressId: 'a');
        expect(repo.capturedKeys.last, 'key-2');
        expect(repo.capturedMethods.last, 'CASH_ON_DELIVERY');
      });

      test('a method that was tried and lost must be chosen again', () async {
        await controller.loadPreview(shippingAddressId: 'a');
        await fail(unavailable);
        repo.paymentMethods = const [khqrOff, cash];
        await controller.loadPreview(shippingAddressId: 'a');

        expect(controller.selectedPaymentMethod, isNull);
        final calls = repo.capturedKeys.length;
        expect(await controller.placeOrder(shippingAddressId: 'a'), isNull);
        expect(repo.capturedKeys, hasLength(calls));
      });

      test('a new preview never changes a method already shown', () async {
        await controller.loadPreview(shippingAddressId: 'a');
        expect(controller.selectedPaymentMethod, PaymentMethod.bakongKhqr);
        repo.paymentMethods = const [khqrOff, cash];
        await controller.loadPreview(shippingAddressId: 'a', promoCode: 'X');
        expect(controller.selectedPaymentMethod, isNull);
      });

      test('an older backend gets no payment method', () async {
        repo.paymentMethods = const [];
        await controller.loadPreview(shippingAddressId: 'a');
        await controller.placeOrder(shippingAddressId: 'a');
        expect(repo.capturedMethods, [null]);
      });

      test('uses the store list until the preview arrives', () {
        final early = CheckoutController(
          checkoutRepository: repo,
          initialPaymentMethods: const [cash],
        );
        expect(early.paymentMethods, const [cash]);
        expect(early.selectedPaymentMethod, PaymentMethod.cashOnDelivery);
      });
    });
  });
}
