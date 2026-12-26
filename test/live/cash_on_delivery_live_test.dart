// Places, cancels, delivers and refunds real orders, and switches payment
// methods off and on. Use a throwaway database, never the shop's own.
//   flutter test test/live/cash_on_delivery_live_test.dart
//     --dart-define=API_BASE_URL=http://localhost:8090/api/v1
//     --dart-define=LIVE_CUSTOMER_TOKEN=... --dart-define=LIVE_ADMIN_TOKEN=...
import 'dart:io';

import 'package:ecormmerce_ma/controllers/checkout_controller.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _customerToken = String.fromEnvironment('LIVE_CUSTOMER_TOKEN');
const _adminToken = String.fromEnvironment('LIVE_ADMIN_TOKEN');

void main() {
  group(
    'Cash on delivery against a running backend',
    () {
      late AppDependencies deps;
      late ApiClient admin;
      late String addressId;
      late int productId;
      late String variantId;

      Future<void> setMethods({bool khqr = true}) => admin.patch(
        '/admin/settings/payment-methods',
        data: {
          'bakongKhqrEnabled': khqr,
          'cashOnDeliveryEnabled': true,
          'defaultPaymentMethod': khqr ? 'BAKONG_KHQR' : 'CASH_ON_DELIVERY',
        },
      );

      Future<int> stock() async => (await deps.catalogRepository.getProductById(
        productId,
      )).variants.firstWhere((v) => v.id == variantId).stockQuantity;

      /// Checkout with one item in the bag and the preview loaded.
      Future<CheckoutController> openCheckout() async {
        await deps.cartRepository.clearCart();
        await deps.cartRepository.addItem(variantId: variantId, quantity: 1);
        await deps.cartController.loadCart(refresh: true);
        final checkout = deps.createCheckoutController();
        addTearDown(checkout.dispose);
        await checkout.loadPreview(shippingAddressId: addressId);
        expect(checkout.previewError, isNull);
        return checkout;
      }

      Future<CheckoutOrder> placeCashOrder() async {
        final checkout = await openCheckout();
        checkout.selectPaymentMethod(PaymentMethod.cashOnDelivery);
        final order = await checkout.placeOrder(shippingAddressId: addressId);
        expect(checkout.placeOrderError, isNull);
        return order!;
      }

      setUpAll(() async {
        HttpOverrides.global = null;
        final config = AppConfig.resolve(isAndroid: false);
        deps = AppDependencies.createDefault(
          config: config,
          authRepository: FakeAuthRepository(
            signedIn: true,
            accessToken: _customerToken,
          ),
        );
        admin = ApiClient(
          config: config,
          accessTokenProvider: () => _adminToken,
        );
        await setMethods();
        await deps.storefrontController.bootstrap();

        final address = await deps.addressRepository.createAddress(
          UserAddress(
            id: '',
            label: 'Home',
            recipientName: 'Sokha Vannak',
            phone: '+85512345678',
            isDefault: false,
            street: 'No. 42, Preah Norodom Blvd',
            city: 'Phnom Penh',
            country: 'Cambodia',
          ),
        );
        addressId = address.id;

        final page = await deps.catalogRepository.getProducts(
          const CatalogProductQuery(page: 0, size: 20),
        );
        for (final item in page.payload) {
          final product = await deps.catalogRepository.getProductById(item.id);
          final inStock = product.variants.where((v) => v.stockQuantity > 5);
          if (inStock.isEmpty) continue;
          productId = product.id;
          variantId = inStock.first.id;
          return;
        }
        fail('No product with enough stock. Seed the catalog first.');
      });

      tearDownAll(() => setMethods());

      test('settings and preview offer both methods', () async {
        final settings = deps.storefrontController.settings;
        expect(settings.availablePaymentMethods, hasLength(2));
        final checkout = await openCheckout();
        expect(checkout.paymentMethods.map((o) => o.method), [
          PaymentMethod.bakongKhqr,
          PaymentMethod.cashOnDelivery,
        ]);
        expect(checkout.paymentMethods.every((o) => o.enabled), isTrue);
        expect(checkout.selectedPaymentMethod, PaymentMethod.bakongKhqr);
      });

      test('a cash order can be cancelled and the stock returns', () async {
        final before = await stock();
        final placed = await placeCashOrder();
        expect(placed.isCashOnDelivery, isTrue);
        expect(placed.status, 'PROCESSING');
        expect(placed.paymentExpiresAt, isNull);
        expect(placed.exchangeRate, greaterThan(0));
        expect(placed.shippingAddress?.recipientName, 'Sokha Vannak');
        expect(await stock(), before - 1);

        final detail = await deps.orderRepository.getOrderDetail(
          placed.orderId,
        );
        expect(detail.isCashDue, isTrue);
        expect(detail.canCancel, isTrue);
        expect(detail.canPayNow(), isFalse);
        expect(detail.isRefundEligible(), isFalse);

        final page = await deps.orderRepository.getOrders();
        final summary = page.payload.firstWhere(
          (o) => o.orderId == placed.orderId,
        );
        expect(summary.isCashDue, isTrue);

        final cancelled = await deps.orderRepository.cancelOrder(
          placed.orderId,
        );
        expect(cancelled.status, OrderStatus.cancelled);
        expect(cancelled.isCashDue, isFalse);
        expect(await stock(), before);
      });

      test('KHQR switched off during checkout asks for a new choice', () async {
        final checkout = await openCheckout();
        expect(checkout.selectedPaymentMethod, PaymentMethod.bakongKhqr);
        await setMethods(khqr: false);
        addTearDown(setMethods);

        expect(await checkout.placeOrder(shippingAddressId: addressId), isNull);
        expect(checkout.isConflictError, isTrue);

        await checkout.loadPreview(shippingAddressId: addressId);
        expect(checkout.selectedPaymentMethod, isNull);
        final khqr = checkout.paymentMethods.firstWhere(
          (o) => o.method == PaymentMethod.bakongKhqr,
        );
        expect(khqr.enabled, isFalse);
        expect(khqr.unavailableReason, isNotEmpty);

        checkout.selectPaymentMethod(PaymentMethod.cashOnDelivery);
        final order = await checkout.placeOrder(shippingAddressId: addressId);
        expect(order?.isCashOnDelivery, isTrue);
        await deps.orderRepository.cancelOrder(order!.orderId);
      });

      test('a delivered cash order can be refunded', () async {
        final placed = await placeCashOrder();
        for (final step in [
          'ready-for-pickup',
          'dispatch',
          'out-for-delivery',
          'deliver',
        ]) {
          await admin.post('/admin/orders/${placed.orderId}/$step', data: {});
        }
        final detail = await deps.orderRepository.getOrderDetail(
          placed.orderId,
        );
        expect(detail.status, OrderStatus.delivered);
        expect(detail.isCashDue, isFalse);
        expect(detail.isRefundEligible(), isTrue);
        expect(detail.refundEligibleUntil, isNotNull);

        final refund = await deps.refundRepository.submitRefundRequest(
          orderId: placed.orderId,
          reason: 'Does not fit',
          idempotencyKey: 'live-refund-${placed.orderId}',
          customerRefundAccount: 'sokha@bank',
        );
        expect(refund.orderId, placed.orderId);
      });

      test('a KHQR order still gets a QR code', () async {
        final checkout = await openCheckout();
        final order = await checkout.placeOrder(shippingAddressId: addressId);
        expect(order?.isCashOnDelivery, isFalse);
        expect(order?.status, 'PAYMENT_PENDING');
        expect(order?.paymentExpiresAt, isNotNull);
        final payment = await deps.paymentRepository.initiateKhqr(
          orderId: order!.orderId,
        );
        expect(payment.qrPayload, isNotEmpty);
        await deps.orderRepository.cancelOrder(order.orderId);
      });
    },
    skip: _customerToken.isEmpty || _adminToken.isEmpty
        ? 'Opt-in: needs a running backend and two tokens.'
        : false,
  );
}
