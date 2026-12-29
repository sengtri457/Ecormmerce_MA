import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/home/widgets/home_section_header.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/profile/saved_addresses_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _now = DateTime(2026, 12, 21, 14);

final _unpaid = OrderDetail(
  orderId: 'o-1',
  orderNumber: 'MA-0001',
  status: OrderStatus.paymentPending,
  createdAt: _now,
  paymentExpiresAt: _now.add(const Duration(minutes: 5)),
  subtotal: 100,
  shippingFee: 0,
  discountAmount: 0,
  totalAmount: 100,
);

Future<void> _pump(
  WidgetTester tester,
  FakeAppHarness harness,
  Widget screen,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await harness.dependencies.storefrontController.bootstrap();
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openOrder(WidgetTester tester, {DateTime? now}) async {
  Navigator.push(
    tester.element(find.byType(GlassFloatingNavBar)),
    MaterialPageRoute(
      builder: (_) =>
          OrderDetailScreen(orderId: 'o-1', clock: () => now ?? _now),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  FakeAppHarness withOrder() =>
      buildFakeAppHarness(signedIn: true)..orderRepo.putOrder(_unpaid);

  testWidgets('CONTINUE SHOPPING opens Home from any tab', (tester) async {
    await _pump(tester, withOrder(), const MainNavScreen());
    int tab() => tester
        .widget<GlassFloatingNavBar>(find.byType(GlassFloatingNavBar))
        .currentIndex;
    await tester.tap(find.byTooltip('Wishlist'));
    await tester.pumpAndSettle();
    expect(tab(), 2);

    await _openOrder(tester);
    await tester.ensureVisible(find.text('CONTINUE SHOPPING'));
    await tester.tap(find.text('CONTINUE SHOPPING'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsNothing);
    expect(tab(), 0);
  });

  testWidgets(
    'order details close with the back swipe',
    (tester) async {
      await _pump(tester, withOrder(), const MainNavScreen());
      await _openOrder(tester);
      await tester.dragFrom(const Offset(5, 400), const Offset(350, 0));
      await tester.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('an unpaid order says until when it can be paid', (tester) async {
    await _pump(tester, withOrder(), const MainNavScreen());
    await _openOrder(tester);
    expect(
      find.text('Pay before 2:05 PM, or it will be cancelled.'),
      findsOneWidget,
    );
    expect(find.text('PAY NOW'), findsOneWidget);
  });

  testWidgets('an unpaid order past its time offers no payment', (
    tester,
  ) async {
    await _pump(tester, withOrder(), const MainNavScreen());
    await _openOrder(tester, now: _now.add(const Duration(minutes: 6)));
    expect(find.textContaining('The time to pay has passed'), findsOneWidget);
    expect(find.text('PAY NOW'), findsNothing);
  });

  testWidgets('guests can open help and policies', (tester) async {
    await _pump(tester, buildFakeAppHarness(), const UserProfileScreen());
    expect(find.text('SIGN IN'), findsOneWidget);
    await tester.ensureVisible(find.text('Refund Policy'));
    await tester.tap(find.text('Refund Policy'));
    await tester.pumpAndSettle();
    expect(find.text('Refund policy'), findsOneWidget);
  });

  testWidgets('a new address starts with the name and phone on file', (
    tester,
  ) async {
    final harness = buildFakeAppHarness(signedIn: true);
    await harness.dependencies.authController.restoreSession();
    await _pump(tester, harness, const SavedAddressesScreen());
    await tester.tap(find.text('ADD NEW ADDRESS'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Chan Lina'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '+85512345678'), findsOneWidget);
  });

  testWidgets('Home has no links to a list that does not exist', (
    tester,
  ) async {
    final harness = buildFakeAppHarness();
    harness.storefrontRepo.banners = const [
      StoreBanner(id: 'b-1', title: 'WINTER SALE', imageUrl: ''),
    ];
    await _pump(tester, harness, const MainNavScreen());
    expect(find.text('EXPLORE'), findsNothing);
    await tester.tap(find.text('WINTER SALE'));
    await tester.pumpAndSettle();
    expect(find.byType(ProductListScreen), findsNothing);
    expect(
      find.descendant(
        of: find.widgetWithText(HomeSectionHeader, 'Best Selling'),
        matching: find.text('View all'),
      ),
      findsNothing,
    );
  });

  testWidgets('the wishlist asks for a size before adding', (tester) async {
    final harness = buildFakeAppHarness(
      signedIn: true,
      initialWishlistItems: [
        for (final product in defaultFakeProducts())
          WishlistItem.fromProduct(product),
      ],
    );
    await _pump(tester, harness, const WishlistScreen());
    expect(find.text('CHOOSE SIZE'), findsOneWidget);

    // The sweater has one size, the blazer has two.
    await tester.tap(find.text('SELECT ALL'));
    await tester.pump();
    await tester.tap(find.text('ADD (2) TO BAG'));
    await tester.pumpAndSettle();
    expect(harness.cartRepo.items.single.variantId, 'var-102-m');
    expect(
      find.text(
        'Added 1 item(s) to your bag. Choose a size for 1 item(s) first.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('ADD TO BAG').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(AppButton, 'ADD TO BAG'));
    await tester.pumpAndSettle();
    expect(harness.cartRepo.items.last.variantId, 'var-101-m');
  });
}
