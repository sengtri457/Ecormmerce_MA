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
  testWidgets('the bag button floats alone once an item is selected', (
    tester,
  ) async {
    await _pumpWishlistTab(tester);
    expect(find.byType(StickyBottomBar), findsNothing);

    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    final button = find.descendant(
      of: find.byType(StickyBottomBar),
      matching: find.byType(AppButton),
    );
    expect(
      find.descendant(
        of: find.byType(StickyBottomBar),
        matching: find.byType(AtelierGlassSurface),
      ),
      findsNothing,
    );
    final dock = tester.getRect(button);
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
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    final button = find.descendant(
      of: find.byType(StickyBottomBar),
      matching: find.byType(AppButton),
    );
    expect(
      tester.getRect(find.byType(WishlistItemCard).last).bottom,
      lessThanOrEqualTo(tester.getRect(button).top),
    );
  });

  testWidgets('add-to-bag SnackBar goes away and frees the nav bar', (
    tester,
  ) async {
    await _pumpWishlistTab(tester);

    await tester.tap(find.text('Add to bag'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(
      find
          .descendant(
            of: find.byType(GlassFloatingNavBar),
            matching: find.text('Bag'),
          )
          .hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('bulk add ignores a second tap and shows a visible spinner', (
    tester,
  ) async {
    final harness = await _pumpWishlistTab(tester);
    harness.cartRepo.addItemGate = Completer<void>();

    await tester.tap(find.text('Select all'));
    await tester.pump();
    final center = tester.getCenter(find.text('Add (1) to bag'));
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

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(harness.wishlistRepo.items.single.productId, 102);
  });
}
