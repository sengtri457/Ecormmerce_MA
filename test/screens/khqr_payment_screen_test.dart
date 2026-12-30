import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/payment_models.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/repositories/payment_repository.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/payment/payment_success_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khqr_sdk/khqr_sdk.dart';

import '../helpers/khqr_fixtures.dart';

final String _validQr = buildValidKhqrPayload(amount: 108.0);

class _FakeStorefrontRepo implements StorefrontRepository {
  @override
  Future<List<StoreBanner>> getBanners() async => const [];

  @override
  Future<PublicStoreSettings> getSettings() async => const PublicStoreSettings(
    storeName: 'MA Atelier',
    refundWindowDays: 7,
    refundPolicySummary: 'Eligible for refund within 7 days of payment.',
  );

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

class _FakePaymentRepo implements PaymentRepository {
  final bool markPaidOnVerify;
  final bool startExpired;
  final List<String> qrPayloads;
  int failNextInitiateCount;

  _FakePaymentRepo({
    this.markPaidOnVerify = true,
    this.startExpired = false,
    List<String>? qrPayloads,
    this.failNextInitiateCount = 0,
  }) : qrPayloads = qrPayloads ?? [];

  KhqrPayment _payment({required bool paid, required bool expired}) {
    final payload = (!paid && qrPayloads.isNotEmpty)
        ? qrPayloads.removeAt(0)
        : _validQr;
    return KhqrPayment(
      paymentId: 'pay-1',
      orderId: 'ord-1',
      orderNumber: 'MA-20261221-001',
      orderStatus: paid ? 'PAID' : (expired ? 'EXPIRED' : 'PENDING_PAYMENT'),
      paymentStatus: paid
          ? PaymentStatus.paid
          : (expired ? PaymentStatus.expired : PaymentStatus.pending),
      amount: 108.0,
      currency: 'USD',
      qrPayload: payload,
      deepLink: 'bakong://pay?qr=test',
      providerTransactionId: paid ? 'BAKONG-TXN-77' : null,
      expiresAt: expired
          ? DateTime.now().subtract(const Duration(seconds: 10))
          : DateTime.now().add(const Duration(minutes: 10)),
    );
  }

  @override
  Future<KhqrPayment> initiateKhqr({
    required String orderId,
    String? currency,
  }) async {
    if (failNextInitiateCount > 0) {
      failNextInitiateCount--;
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Bakong gateway temporarily unavailable.',
      );
    }
    return _payment(paid: false, expired: startExpired);
  }

  @override
  Future<KhqrPayment> getPaymentStatus(String orderId) async =>
      _payment(paid: false, expired: startExpired);

  @override
  Future<KhqrPayment> verifyPayment(String orderId) async =>
      _payment(paid: markPaidOnVerify, expired: startExpired);
}

void main() {
  final sampleOrder = const CheckoutOrder(
    orderId: 'ord-1',
    orderNumber: 'MA-20261221-001',
    status: 'PENDING_PAYMENT',
    subtotal: 120.0,
    shippingFee: 0.0,
    discountAmount: 12.0,
    totalAmount: 108.0,
    currency: 'USD',
    estimatedShipDate: '2026-12-22',
    refundWindowDays: 7,
  );

  testWidgets('KhqrPaymentScreen renders QR, launches deep link, polls to PAID, and transitions to PaymentSuccessScreen', (
    tester,
  ) async {
    Uri? launchedUri;
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      storefrontRepository: _FakeStorefrontRepo(),
      paymentRepository: _FakePaymentRepo(markPaidOnVerify: true),
    );
    await deps.storefrontController.bootstrap();

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(
          home: KhqrPaymentScreen(
            order: sampleOrder,
            onLaunchDeepLink: (uri) async {
              launchedUri = uri;
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(KhqrCardWidget), findsOneWidget);
    expect(find.text('Check payment status'), findsOneWidget);
    // Amount is drawn inside KhqrCardWidget; the caption proves the payload
    // was decoded by khqr_sdk (city + bill number from the EMVCo tags).
    expect(find.text('Phnom Penh · Bill #MA-20261221-001'), findsOneWidget);
    expect(find.textContaining('Expires in '), findsOneWidget);
    expect(find.text('Estimated Ship Date: Dec 22, 2026'), findsOneWidget);

    await tester.ensureVisible(find.text('Open in Bakong'));
    await tester.tap(find.text('Open in Bakong'));
    await tester.pump();
    expect(launchedUri?.toString(), 'bakong://pay?qr=test');

    // Manual verify transitions to PaymentSuccessScreen with ship date & refund policy
    await tester.ensureVisible(find.text('Check payment status'));
    await tester.tap(find.text('Check payment status'));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('MA-20261221-001'), findsOneWidget);
    expect(find.text('\$108.00 USD'), findsOneWidget);
    expect(find.text('Estimated Ship Date: Dec 22, 2026'), findsOneWidget);
    expect(
      find.text('Eligible for refund within 7 days of payment.'),
      findsOneWidget,
    );
    expect(find.textContaining('GPS'), findsNothing);
    expect(find.textContaining('courier'), findsNothing);

    await tester.ensureVisible(find.text('View order details'));
    await tester.tap(find.text('View order details'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
  });

  testWidgets('KhqrPaymentScreen shows expired state cleanly', (tester) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      storefrontRepository: _FakeStorefrontRepo(),
      paymentRepository: _FakePaymentRepo(startExpired: true),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(home: KhqrPaymentScreen(order: sampleOrder)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Payment expired'), findsOneWidget);
    expect(find.text('Check status'), findsOneWidget);
  });

  testWidgets('KhqrPaymentScreen handles corrupted QR overlay and recovers via REGENERATE QR', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      storefrontRepository: _FakeStorefrontRepo(),
      paymentRepository: _FakePaymentRepo(
        qrPayloads: ['CORRUPTED-QR-PAYLOAD', _validQr],
      ),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(home: KhqrPaymentScreen(order: sampleOrder)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Regenerate QR'), findsOneWidget);
    expect(find.text('Open in Bakong'), findsNothing);
    final checkBtn = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Check payment status'),
    );
    expect(checkBtn.onPressed, isNull);

    await tester.ensureVisible(find.text('Regenerate QR'));
    await tester.tap(find.text('Regenerate QR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Regenerate QR'), findsNothing);
    expect(find.text('Open in Bakong'), findsOneWidget);
    expect(find.text('Phnom Penh · Bill #MA-20261221-001'), findsOneWidget);
  });

  testWidgets('KhqrPaymentScreen shows error state on initiate failure and recovers via RETRY KHQR', (
    tester,
  ) async {
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      storefrontRepository: _FakeStorefrontRepo(),
      paymentRepository: _FakePaymentRepo(failNextInitiateCount: 1),
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(home: KhqrPaymentScreen(order: sampleOrder)),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Unable to start payment'), findsOneWidget);
    expect(find.text('Bakong gateway temporarily unavailable.'), findsOneWidget);
    expect(find.text('Retry KHQR'), findsOneWidget);

    await tester.tap(find.text('Retry KHQR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(KhqrCardWidget), findsOneWidget);
    expect(find.text('Open in Bakong'), findsOneWidget);
  });
}
