import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/store_policy_copy.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_accordion_section.dart';
import 'package:ecormmerce_ma/screens/refunds/refund_request_screen.dart';
import 'package:ecormmerce_ma/screens/splash/splash_screen.dart';
import 'package:ecormmerce_ma/widgets/policy_sheets.dart';
import 'package:ecormmerce_ma/widgets/trust_badges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _rawEnum = RegExp(r'\b[A-Z]+_[A-Z_]+\b');

List<String> _visibleTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .toList();

OrderDetail _order(OrderStatus status) => OrderDetail(
  orderId: 'ord-copy',
  orderNumber: 'MA-COPY',
  status: status,
  subtotal: 80,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 80,
);

void main() {
  test('shipping and refund copy follow the settings', () {
    const s = PublicStoreSettings();
    expect(s.shippingSummary, 'Free over \$100, otherwise \$2.50');
    expect(s.refundWindowTitle, '7-DAY REFUNDS');
    expect(
      const PublicStoreSettings(standardShippingFee: 0).shippingSummary,
      'Free on every order',
    );
    expect(
      const PublicStoreSettings(freeShippingThreshold: 0).shippingSummary,
      'Free on every order',
    );
    expect(
      const PublicStoreSettings(refundWindowDays: 0).refundWindowTitle,
      'REFUND POLICY',
    );
  });

  test('payment method label', () {
    expect(paymentMethodLabel('BAKONG_KHQR'), 'Bakong KHQR');
    expect(paymentMethodLabel('CASH_ON_DELIVERY'), 'Cash on delivery');
  });

  testWidgets('policy text mentions cash only when the store offers it', (
    tester,
  ) async {
    Future<void> open(List<PaymentMethodOption> methods) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showPrivacySheet(
                context,
                PublicStoreSettings(
                  storeName: 'MA Atelier',
                  availablePaymentMethods: methods,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    await open(const []);
    expect(
      find.text(
        'All orders are processed via Bakong KHQR. MA Atelier does not store card numbers on file.',
      ),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());

    await open(const [
      PaymentMethodOption(method: PaymentMethod.cashOnDelivery),
    ]);
    expect(
      find.text(
        'Pay with Bakong KHQR or cash on delivery. MA Atelier does not store card numbers on file.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('TrustBadges shows the store shipping and refund terms', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TrustBadges(
            settings: PublicStoreSettings(
              standardShippingFee: 5,
              freeShippingThreshold: 50,
              refundWindowDays: 14,
            ),
          ),
        ),
      ),
    );

    final texts = _visibleTexts(tester);
    expect(texts, contains('Free over \$50, otherwise \$5'));
    expect(texts, contains('14-DAY REFUNDS'));
  });

  testWidgets('Product accordion makes no invented delivery or model claims', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductAccordionSection(
              product: Product.fromJson(const {'id': 1, 'title': 'Coat'}),
              settings: const PublicStoreSettings(),
              onOpenSizeGuide: () {},
              onContactSupport: () {},
            ),
          ),
        ),
      ),
    );

    for (final title in [
      'THE DETAIL',
      'SIZE & FIT',
      'DELIVERY & RETURNS',
      'CUSTOMER CARE',
    ]) {
      await tester.ensureVisible(find.text(title));
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
    }

    final texts = _visibleTexts(tester).join('\n');
    expect(texts, isNot(contains('14-day')));
    expect(texts, isNot(contains('Complimentary')));
    expect(texts, isNot(contains('188cm')));
    expect(texts, contains('• Delivery: Free over \$100, otherwise \$2.50.'));
  });

  testWidgets('OrderDetailScreen shows labels, not enum names', (tester) async {
    final harness = buildFakeAppHarness(signedIn: true);
    harness.orderRepo.putOrder(_order(OrderStatus.readyForPickup));

    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: const MaterialApp(home: OrderDetailScreen(orderId: 'ord-copy')),
      ),
    );
    await tester.pumpAndSettle();

    final texts = _visibleTexts(tester);
    expect(texts, contains('Ready for Pickup'));
    expect(texts, contains('Bakong KHQR'));
    expect(texts.where(_rawEnum.hasMatch), isEmpty);
  });

  testWidgets('RefundRequestScreen ineligible notice has no enum names', (
    tester,
  ) async {
    final harness = buildFakeAppHarness(signedIn: true);

    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(
          home: RefundRequestScreen(order: _order(OrderStatus.dispatched)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final texts = _visibleTexts(tester);
    expect(texts.join('\n'), contains('not currently eligible'));
    expect(texts.where(_rawEnum.hasMatch), isEmpty);
  });

  testWidgets('SplashScreen uses the store name and no invented cities', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppScope(
        dependencies: buildFakeAppDependencies(),
        child: const MaterialApp(home: SplashScreen()),
      ),
    );

    final texts = _visibleTexts(tester);
    expect(texts, contains('MA ATELIER'));
    expect(texts.join('\n'), isNot(contains('NEW YORK')));

    await tester.pump(const Duration(milliseconds: 2500));
    await tester.pumpAndSettle();
  });
}
