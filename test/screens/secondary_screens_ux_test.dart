import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/helpers/app_dimensions.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/profile/edit_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/saved_addresses_screen.dart';
import 'package:ecormmerce_ma/screens/refunds/refund_request_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _unpaid = OrderDetail(
  orderId: 'o-1',
  orderNumber: 'MA-0001',
  status: OrderStatus.paymentPending,
  paymentExpiresAt: DateTime.now().add(const Duration(minutes: 5)),
  subtotal: 100,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 100,
);

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1600);
  addTearDown(tester.view.reset);
  final harness = buildFakeAppHarness(signedIn: true, initialOrders: [_unpaid]);
  await harness.dependencies.authController.restoreSession();
  await harness.dependencies.storefrontController.bootstrap();
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('search suggestions line up with the search field', (
    tester,
  ) async {
    await _pump(
      tester,
      const ProductListScreen(categorySlug: 'all', autofocusSearch: true),
    );

    expect(tester.getTopLeft(find.text('Trending')).dx, AppSpacing.lg);
  });

  testWidgets('an unpaid order has one main button: PAY NOW', (tester) async {
    await _pump(tester, const OrderDetailScreen(orderId: 'o-1'));

    final main = tester
        .widgetList<AppButton>(find.byType(AppButton))
        .where((button) => button.variant == AppButtonVariant.primary);
    expect(main.map((button) => button.text), ['PAY NOW']);
  });

  testWidgets('a status tag has the tag radius, not the button one', (
    tester,
  ) async {
    await _pump(tester, const OrderHistoryScreen());

    final tag = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('PENDING PAYMENT'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(
      (tag.decoration! as BoxDecoration).borderRadius,
      BorderRadius.circular(AppRadius.micro),
    );
  });

  for (final (name, screen) in [
    ('addresses', const SavedAddressesScreen()),
    ('edit profile', const EditProfileScreen()),
    ('refund', RefundRequestScreen(order: _unpaid)),
  ]) {
    testWidgets('$name uses the same background as its app bar', (
      tester,
    ) async {
      await _pump(tester, screen);

      expect(
        tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
        AppColors.background,
      );
    });
  }
}
