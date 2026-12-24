import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:ecormmerce_ma/screens/category/widgets/category_pillar_card.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

void main() {
  late FakeAppHarness harness;

  setUp(() {
    harness = buildFakeAppHarness();
    harness.storefrontRepo.departmentsIncludeCategories = false;
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(home: screen),
      ),
    );
  }

  testWidgets('Category opened before departments arrive still loads them', (
    tester,
  ) async {
    final gate = harness.storefrontRepo.departmentsGate = Completer<void>();
    unawaited(harness.dependencies.storefrontController.bootstrap());

    await pumpScreen(tester, const CategoryScreen());
    await tester.pump();
    expect(find.byType(CategoryPillarCard), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CategoryPillarCard), findsWidgets);
  });

  testWidgets('Category does not claim to be empty while loading', (
    tester,
  ) async {
    await harness.dependencies.storefrontController.bootstrap();
    final gate = harness.storefrontRepo.categoriesGate = Completer<void>();

    await pumpScreen(tester, const CategoryScreen());
    await tester.pump();
    expect(find.textContaining('No categories available'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CategoryPillarCard), findsWidgets);
  });

  testWidgets('RETRY loads the categories that failed', (tester) async {
    await harness.dependencies.storefrontController.bootstrap();
    harness.storefrontRepo.failCategories = true;

    await pumpScreen(tester, const CategoryScreen());
    await tester.pumpAndSettle();
    expect(find.text('Unable to load categories right now.'), findsOneWidget);

    harness.storefrontRepo.failCategories = false;
    await tester.ensureVisible(find.text('RETRY'));
    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();
    expect(find.byType(CategoryPillarCard), findsWidgets);
    expect(
      harness.dependencies.storefrontController.errorMessage,
      isNull,
    );
  });

  testWidgets('Home department tapped before departments arrive still loads', (
    tester,
  ) async {
    final storefront = harness.dependencies.storefrontController;
    final gate = harness.storefrontRepo.departmentsGate = Completer<void>();
    unawaited(storefront.bootstrap());

    await pumpScreen(tester, HomeScreen(onNavigateTab: (_) {}));
    await tester.pump();
    await tester.tap(find.text('WOMEN'));
    await tester.pump();

    gate.complete();
    await tester.pumpAndSettle();
    expect(storefront.productsForDepartmentSlug('women'), isNotNull);
  });

  test('simultaneous requests for one department fetch it once', () async {
    final storefront = harness.dependencies.storefrontController;

    await Future.wait([
      storefront.ensureDepartmentLoaded('women'),
      storefront.ensureDepartmentLoaded('women'),
    ]);

    expect(harness.storefrontRepo.categoryRequests, 1);
    expect(storefront.categoriesForDepartmentSlug('women'), isNotEmpty);
  });
}
