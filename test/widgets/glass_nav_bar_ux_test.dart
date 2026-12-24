import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

final _cartItem = CartItem(
  id: 'ci-1',
  productId: 101,
  variantId: 'var-101-m',
  title: 'STRUCTURED WOOL BLAZER',
  brand: 'MA Atelier',
  price: 120.0,
  originalPrice: 120.0,
  color: 'Black',
  size: 'M',
  quantity: 3,
  availableStock: 5,
  available: true,
  imageUrl: '',
);

void main() {
  const labels = ['Home', 'Category', 'Wishlist', 'Bag', 'Account'];

  Finder inNav(Finder matching) =>
      find.descendant(of: find.byType(GlassFloatingNavBar), matching: matching);

  Future<void> pumpBar(
    WidgetTester tester, {
    int currentIndex = 0,
    double width = 390,
    double textScale = 1,
    ValueChanged<int>? onTap,
  }) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          bottomNavigationBar: GlassFloatingNavBar(
            currentIndex: currentIndex,
            onTap: onTap ?? (_) {},
            bagBadgeCount: 3,
            wishlistBadgeCount: 120,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    Widget home = const MainNavScreen(),
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final harness = buildFakeAppHarness(
      signedIn: true,
      initialCartItems: [_cartItem],
      initialWishlistItems: [
        WishlistItem.fromProduct(defaultFakeProducts().first),
      ],
    );
    await harness.dependencies.cartController.ensureLoaded();
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(home: home),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('GlassFloatingNavBar', () {
    testWidgets('shows labels in order and reports the tapped index', (
      tester,
    ) async {
      final tapped = <int>[];
      await pumpBar(tester, onTap: tapped.add);

      for (final label in labels) {
        await tester.tap(inNav(find.text(label)));
      }
      expect(tapped, [0, 1, 2, 3, 4]);
      expect(inNav(find.byType(Image)), findsNothing);
      expect(inNav(find.byIcon(Icons.shopping_bag_outlined)), findsOneWidget);
    });

    testWidgets('badge is white with black text only on the active tab', (
      tester,
    ) async {
      await pumpBar(tester, currentIndex: 3);

      Badge badgeOf(String count) => tester.widget<Badge>(
        find.ancestor(of: find.text(count), matching: find.byType(Badge)),
      );
      expect(badgeOf('3').backgroundColor, AppColors.white);
      expect(badgeOf('3').textColor, AppColors.black);
      expect(badgeOf('99+').backgroundColor, AppColors.saleRed);
      expect(badgeOf('99+').textColor, AppColors.white);
    });

    testWidgets('each tab is announced once, with its count', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpBar(tester, currentIndex: 3);

      expect(find.bySemanticsLabel('Home'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Bag, 3')),
        isSemantics(isButton: true, isSelected: true, hasTapAction: true),
      );
      semantics.dispose();
    });

    testWidgets('fits a 320px phone with large text', (tester) async {
      await pumpBar(tester, width: 320, textScale: 1.6);

      expect(tester.takeException(), isNull);
      for (final label in labels) {
        final size = tester.getSize(
          find.ancestor(
            of: inNav(find.text(label)),
            matching: find.byType(InkWell),
          ),
        );
        expect(size.width, greaterThanOrEqualTo(44), reason: label);
        expect(size.height, greaterThanOrEqualTo(44), reason: label);
      }
    });
  });

  group('MainNavScreen', () {
    testWidgets('tabs open the matching screen without a back arrow', (
      tester,
    ) async {
      await pumpApp(tester);

      const titles = {
        'Wishlist': 'WISH LIST',
        'Bag': 'SHOPPING BAG',
        'Account': 'ACCOUNT',
      };
      for (final label in labels) {
        await tester.tap(inNav(find.text(label)));
        await tester.pumpAndSettle();
        if (titles[label] case final title?) {
          expect(find.text(title), findsOneWidget);
        }
        expect(
          find.byIcon(Icons.arrow_back_ios_new),
          findsNothing,
          reason: label,
        );
      }
    });

    testWidgets('system back returns to Home, then may leave the app', (
      tester,
    ) async {
      await pumpApp(tester);
      final route = ModalRoute.of(tester.element(find.byType(HomeScreen)))!;
      expect(route.popDisposition, RoutePopDisposition.bubble);

      await tester.tap(inNav(find.text('Account')));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<GlassFloatingNavBar>(find.byType(GlassFloatingNavBar))
            .currentIndex,
        0,
      );
    });

    testWidgets('Home bag icon shows the item count and opens the Bag', (
      tester,
    ) async {
      await pumpApp(tester);

      final homeBag = find.descendant(
        of: find.byType(HomeScreen),
        matching: find.byIcon(Icons.shopping_bag_outlined),
      );
      expect(
        find.descendant(
          of: find.ancestor(of: homeBag, matching: find.byType(Badge)),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      await tester.tap(homeBag);
      await tester.pumpAndSettle();
      expect(find.text('SHOPPING BAG'), findsOneWidget);
    });

    testWidgets('WISHLIST on the profile opens the Wishlist tab', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('WISHLIST'));
      await tester.pumpAndSettle();
      expect(find.text('WISH LIST'), findsOneWidget);
      expect(find.byType(GlassFloatingNavBar), findsOneWidget);
    });
  });

  group('Pushed screens', () {
    testWidgets('WISHLIST on a standalone profile opens the Wishlist', (
      tester,
    ) async {
      await pumpApp(tester, home: const UserProfileScreen());
      await tester.tap(find.text('WISHLIST'));
      await tester.pumpAndSettle();
      expect(find.byType(WishlistScreen), findsOneWidget);
    });

    testWidgets('Bag and Wishlist do not stack on each other', (tester) async {
      int openScreens() =>
          find
              .byType(ShoppingBagScreen, skipOffstage: false)
              .evaluate()
              .length +
          find.byType(WishlistScreen, skipOffstage: false).evaluate().length;
      Finder inAppBar(IconData icon) =>
          find.descendant(of: find.byType(AppBar), matching: find.byIcon(icon));

      await pumpApp(tester, home: const ShoppingBagScreen());
      await tester.tap(inAppBar(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(find.text('WISH LIST'), findsOneWidget);
      await tester.tap(inAppBar(Icons.shopping_bag_outlined));
      await tester.pumpAndSettle();
      expect(find.text('SHOPPING BAG'), findsOneWidget);
      expect(openScreens(), 1);

      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, home: const WishlistScreen());
      await tester.tap(inAppBar(Icons.shopping_bag_outlined));
      await tester.pumpAndSettle();
      expect(find.text('SHOPPING BAG'), findsOneWidget);
      await tester.tap(inAppBar(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(find.text('WISH LIST'), findsOneWidget);
      expect(openScreens(), 1);
    });

    testWidgets('GO TO BAG still opens a bag after leaving both screens', (
      tester,
    ) async {
      await pumpApp(
        tester,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ShoppingBagScreen()),
            ),
            child: const Text('OPEN BAG'),
          ),
        ),
      );
      await tester.tap(find.text('OPEN BAG'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(Icons.favorite_border),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ADD TO BAG'));
      await tester.pumpAndSettle();
      final goToBag = tester.widget<SnackBarAction>(
        find.byType(SnackBarAction),
      );
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
        await tester.pumpAndSettle();
      }
      expect(find.text('OPEN BAG'), findsOneWidget);

      goToBag.onPressed();
      await tester.pumpAndSettle();
      expect(find.byType(ShoppingBagScreen), findsOneWidget);
    });
  });
}
