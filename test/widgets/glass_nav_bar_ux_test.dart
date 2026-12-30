import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/helpers/app_dimensions.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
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
    ValueChanged<int>? onReselect,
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
            onReselect: onReselect,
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

    testWidgets(
      'uses a floating Liquid Glass capsule with a sliding brown active capsule',
      (tester) async {
        await pumpBar(tester, currentIndex: 3);

        expect(find.byType(AtelierGlassSurface), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);
        final glassRect = tester.getRect(find.byType(AtelierGlassSurface));
        expect(glassRect.left, greaterThanOrEqualTo(16));
        expect(glassRect.right, lessThanOrEqualTo(390 - 16));
        expect(glassRect.height, 64);

        expect(
          tester.widget<Icon>(inNav(find.byIcon(Icons.shopping_bag))).color,
          AppColors.white,
        );
        expect(
          tester.widget<Icon>(inNav(find.byIcon(Icons.favorite_border))).color,
          AppColors.textSecondary,
        );

        Badge badgeOf(String count) => tester.widget<Badge>(
          find.ancestor(of: find.text(count), matching: find.byType(Badge)),
        );
        expect(badgeOf('3').backgroundColor, AppColors.white);
        expect(badgeOf('3').textColor, AppColors.black);
        expect(badgeOf('99+').backgroundColor, AppColors.saleRed);
        expect(badgeOf('99+').textColor, AppColors.white);

        final pill = tester.widget<AnimatedPositioned>(
          inNav(find.byType(AnimatedPositioned)),
        );
        expect(pill.left, greaterThan(0));
        final shape =
            tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: inNav(find.byType(AnimatedPositioned)),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration
                as BoxDecoration;
        expect(shape.color, AppColors.activeNav);
        // Round ends, like the bar around it.
        expect(shape.borderRadius, BorderRadius.circular(AppRadius.capsule));
      },
    );

    testWidgets('sliding active pill respects reduced motion', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              bottomNavigationBar: GlassFloatingNavBar(
                currentIndex: 2,
                onTap: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final pill = tester.widget<AnimatedPositioned>(
        inNav(find.byType(AnimatedPositioned)),
      );
      expect(pill.duration, Duration.zero);
    });

    testWidgets('tapping the open tab again reports a reselect', (
      tester,
    ) async {
      final tapped = <int>[];
      final reselected = <int>[];
      await pumpBar(
        tester,
        currentIndex: 3,
        onTap: tapped.add,
        onReselect: reselected.add,
      );

      await tester.tap(inNav(find.text('Bag')));
      await tester.tap(inNav(find.text('Home')));
      expect(reselected, [3]);
      expect(tapped, [0]);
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
        'Wishlist': 'Wishlist',
        'Bag': 'Bag',
        'Account': 'Account',
      };
      for (final label in labels) {
        await tester.tap(inNav(find.text(label)));
        await tester.pumpAndSettle();
        if (titles[label] case final title?) {
          expect(find.widgetWithText(AppBar, title), findsOneWidget);
        }
        expect(
          find.byIcon(Icons.arrow_back_ios_new),
          findsNothing,
          reason: label,
        );
      }
    });

    testWidgets('extends body behind the floating glass nav bar', (
      tester,
    ) async {
      await pumpApp(tester);

      final scaffold = tester.widget<Scaffold>(
        find
            .descendant(
              of: find.byType(MainNavScreen),
              matching: find.byType(Scaffold),
            )
            .first,
      );
      expect(scaffold.extendBody, isTrue);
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

    testWidgets('tabs do not repeat the bag and wishlist icons', (
      tester,
    ) async {
      await pumpApp(tester);

      for (final label in labels.take(4)) {
        await tester.tap(inNav(find.text(label)));
        await tester.pumpAndSettle();
        for (final icon in [
          Icons.shopping_bag_outlined,
          Icons.favorite_border,
        ]) {
          expect(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byIcon(icon),
            ),
            findsNothing,
            reason: label,
          );
        }
      }
    });

    testWidgets('tapping Home again scrolls back to the top', (tester) async {
      await pumpApp(tester);
      final position = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!
          .position;
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));

      await tester.tap(inNav(find.text('Home')));
      await tester.pumpAndSettle();
      expect(position.pixels, 0);
    });

    testWidgets('Account scrolls LOG OUT clear of the floating glass nav bar', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(inNav(find.text('Account')));
      await tester.pumpAndSettle();

      await tester.drag(
        find.descendant(
          of: find.byType(UserProfileScreen),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.text('Log out')).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(GlassFloatingNavBar)).top),
      );
    });

    testWidgets('WISHLIST on the profile opens the Wishlist tab', (
      tester,
    ) async {
      await pumpApp(tester);
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Wishlist').first);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Wishlist'), findsOneWidget);
      expect(find.byType(GlassFloatingNavBar), findsOneWidget);
    });
  });

  group('Pushed screens', () {
    testWidgets('WISHLIST on a standalone profile opens the Wishlist', (
      tester,
    ) async {
      await pumpApp(tester, home: const UserProfileScreen());
      await tester.tap(find.text('Wishlist'));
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
      expect(find.text('Wishlist'), findsOneWidget);
      await tester.tap(inAppBar(Icons.shopping_bag_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Bag'), findsOneWidget);
      expect(openScreens(), 1);

      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, home: const WishlistScreen());
      await tester.tap(inAppBar(Icons.shopping_bag_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Bag'), findsOneWidget);
      await tester.tap(inAppBar(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(find.text('Wishlist'), findsOneWidget);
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
      await tester.tap(find.text('Add to bag'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(AppButton, 'Add to bag'));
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
