import 'dart:async';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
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
      WishlistItem.fromProduct(defaultFakeProducts().first),
    ],
  );
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: const MaterialApp(home: MainNavScreen()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Favorite'));
  await tester.pumpAndSettle();
  return harness;
}

void main() {
  testWidgets('footer button sits above the floating nav bar', (tester) async {
    await _pumpWishlistTab(tester);

    final button = tester.getRect(find.widgetWithText(AppButton, 'GO TO BAG'));
    final nav = tester.getRect(find.byType(GlassFloatingNavBar));
    expect(button.bottom, lessThanOrEqualTo(nav.top));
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
    expect(harness.wishlistRepo.items.single.productId, 101);
  });
}
