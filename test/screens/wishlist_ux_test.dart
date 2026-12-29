import 'dart:async';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/widgets/wishlist_item_card.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/atelier_glass_surface.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:ecormmerce_ma/widgets/sticky_bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

Future<FakeAppHarness> _pumpWishlistTab(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  tester.view.padding = const FakeViewPadding(bottom: 34);
  tester.view.viewPadding = const FakeViewPadding(bottom: 34);
  addTearDown(tester.view.reset);

  final harness = buildFakeAppHarness(
    signedIn: true,
    initialWishlistItems: [
      // Has one size, so it can be added at once.
      WishlistItem.fromProduct(defaultFakeProducts().last),
    ],
  );
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: const MaterialApp(home: MainNavScreen()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Wishlist'));
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  testWidgets('the glass dock floats above the nav bar with no white skirt', (
    tester,
  ) async {
    await _pumpWishlistTab(tester);

    final glass = find.descendant(
      of: find.byType(StickyBottomBar),
      matching: find.byType(AtelierGlassSurface),
    );
    final dock = tester.getRect(glass);
    final nav = tester.getRect(find.byType(GlassFloatingNavBar));
    expect(dock.bottom, nav.top - 8);
    // The list runs behind both, so there is something to see through them.
    expect(tester.getRect(find.byType(ListView)).bottom, greaterThan(nav.top));
  });

  testWidgets('the last item scrolls clear of the dock', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 600);
    tester.view.padding = const FakeViewPadding(bottom: 34);
    addTearDown(tester.view.reset);
    final harness = buildFakeAppHarness(
      signedIn: true,
      initialWishlistItems: [
        for (final product in defaultFakeProducts())
          WishlistItem.fromProduct(product),
      ],
    );
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: const MaterialApp(home: MainNavScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Wishlist'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    final glass = find.descendant(
      of: find.byType(StickyBottomBar),
      matching: find.byType(AtelierGlassSurface),
    );
    expect(
      tester.getRect(find.byType(WishlistItemCard).last).bottom,
      lessThanOrEqualTo(tester.getRect(glass).top),
    );
  });

  testWidgets('add-to-bag SnackBar goes away and frees the footer', (
    tester,
  ) async {
    await _pumpWishlistTab(tester);

    await tester.tap(find.text('ADD TO BAG'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find.widgetWithText(AppButton, 'GO TO BAG (1)').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('bulk add ignores a second tap and shows a visible spinner', (
    tester,
  ) async {
    final harness = await _pumpWishlistTab(tester);
    harness.cartRepo.addItemGate = Completer<void>();

    await tester.tap(find.text('SELECT ALL'));
    await tester.pump();
    final center = tester.getCenter(find.text('ADD (1) TO BAG'));
    await tester.tapAt(center);
    await tester.pump();
    await tester.tapAt(center);
    await tester.pump();
    expect(harness.cartRepo.addItemCalls, 1);

    final spinner = find.byType(CircularProgressIndicator);
    expect(spinner, findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.ancestor(of: spinner, matching: find.byType(ElevatedButton)),
    );
    expect(
      button.style!.backgroundColor!.resolve({WidgetState.disabled}),
      AppColors.black,
    );

    harness.cartRepo.addItemGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('swipe removes the item and UNDO restores it', (tester) async {
    final harness = await _pumpWishlistTab(tester);

    await tester.drag(find.byType(Dismissible), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(harness.wishlistRepo.items, isEmpty);

    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    expect(harness.wishlistRepo.items.single.productId, 102);
  });
}
