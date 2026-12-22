import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

void main() {
  void configureViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('HomeScreen FOR YOU recommendations', () {
    testWidgets('renders FOR YOU, deduplicates impressions, and tracks CLICK on tap', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: false);
      final deps = harness.dependencies;
      await deps.storefrontController.bootstrap();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(home: HomeScreen(onNavigateTab: (_) {})),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('FOR YOU'), findsOneWidget);
      expect(harness.recommendationRepo.forYouCalls, 1);

      final impressions = harness.recommendationRepo.recordedEvents
          .where((e) => e.eventType == RecommendationEventType.impression)
          .toList();
      expect(impressions, isNotEmpty);
      expect(
        impressions.every((e) => e.surface == RecommendationSurface.homeForYou),
        isTrue,
      );
      final impressionCount = impressions.length;

      // Rebuild does not duplicate impressions
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        harness.recommendationRepo.recordedEvents
            .where((e) => e.eventType == RecommendationEventType.impression)
            .length,
        impressionCount,
      );

      // Tap first recommended product card inside FOR YOU -> tracks CLICK & opens ProductDetailScreen
      final blazerFinder = find.text('Structured Wool Blazer').first;
      await tester.ensureVisible(blazerFinder);
      await tester.tap(blazerFinder);
      await tester.pumpAndSettle();

      expect(find.byType(ProductDetailScreen), findsOneWidget);
      final clicks = harness.recommendationRepo.recordedEvents
          .where((e) => e.eventType == RecommendationEventType.click)
          .toList();
      expect(clicks, hasLength(1));
      expect(clicks.single.surface, RecommendationSurface.homeForYou);
      expect(clicks.single.productId, 101);
    });

    testWidgets('hides FOR YOU silently when recommendation API fails', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: false);
      harness.recommendationRepo.failReads = true;
      final deps = harness.dependencies;
      await deps.storefrontController.bootstrap();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(home: HomeScreen(onNavigateTab: (_) {})),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('FOR YOU'), findsNothing);
      expect(find.text('EXCLUSIVE OFFERS'), findsOneWidget);
    });
  });

  group('ProductDetailScreen STYLE WITH recommendations', () {
    testWidgets('records view, loads similar items, tracks CLICK and ADD_TO_BAG attribution', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: true);
      final deps = harness.dependencies;
      final product = harness.catalogRepo.products.first;

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: ProductDetailScreen(
              product: product,
              sourceSurface: RecommendationSurface.homeForYou,
              sourceStrategy: RecommendationStrategy.hybrid,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(deps.recentViewsStore.recentProductIds, contains(product.id));
      expect(harness.recommendationRepo.recordedViews, contains(product.id));
      expect(harness.recommendationRepo.similarCalls, 1);
      expect(find.text('STYLE WITH'), findsOneWidget);
      expect(find.text('Cashmere Knit Sweater'), findsOneWidget);

      // Select in-stock size 'M' via the size picker, then add to bag for ADD_TO_BAG attribution
      await tester.ensureVisible(find.text('SIZE:'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('S').first);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CupertinoPicker), const Offset(0, -44));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SELECT SIZE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ADD TO BAG'));
      await tester.pumpAndSettle();

      expect(
        harness.recommendationRepo.recordedEvents.any(
          (e) =>
              e.eventType == RecommendationEventType.addToBag &&
              e.surface == RecommendationSurface.homeForYou &&
              e.productId == product.id,
        ),
        isTrue,
      );

      // Tap similar product tracks CLICK -> opens its detail screen
      final similarTitle = find.text('Cashmere Knit Sweater');
      await tester.ensureVisible(similarTitle);
      await tester.tap(similarTitle);
      await tester.pumpAndSettle();

      expect(
        harness.recommendationRepo.recordedEvents.any(
          (e) =>
              e.eventType == RecommendationEventType.click &&
              e.surface == RecommendationSurface.productSimilar &&
              e.sourceProductId == product.id &&
              e.productId == 102,
        ),
        isTrue,
      );
    });

    testWidgets('hides STYLE WITH silently when similar API fails', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: false);
      harness.recommendationRepo.failReads = true;
      final deps = harness.dependencies;

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: ProductDetailScreen(
              product: harness.catalogRepo.products.first,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('STYLE WITH'), findsNothing);
    });
  });

  group('ShoppingBagScreen COMPLETE YOUR LOOK cross-sell', () {
    testWidgets('renders cross-sell rail for non-empty bag and tracks CLICK', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: true);
      final deps = harness.dependencies;
      await deps.cartController.addItem(variantId: 'var-101-m', quantity: 1);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: ShoppingBagScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('COMPLETE YOUR LOOK'), findsOneWidget);
      final crossSellCard = find.text('Cashmere Knit Sweater');
      expect(crossSellCard, findsOneWidget);

      await tester.ensureVisible(crossSellCard);
      await tester.tap(crossSellCard);
      await tester.pumpAndSettle();

      expect(find.byType(ProductDetailScreen), findsOneWidget);
      expect(
        harness.recommendationRepo.recordedEvents.any(
          (e) =>
              e.eventType == RecommendationEventType.click &&
              e.surface == RecommendationSurface.bagCrossSell &&
              e.productId == 102,
        ),
        isTrue,
      );
    });

    testWidgets('hides COMPLETE YOUR LOOK silently when cross-sell API fails', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: true);
      harness.recommendationRepo.failReads = true;
      final deps = harness.dependencies;
      await deps.cartController.addItem(variantId: 'var-101-m', quantity: 1);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: ShoppingBagScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('COMPLETE YOUR LOOK'), findsNothing);
      expect(find.text('STRUCTURED WOOL BLAZER'), findsOneWidget);
    });
  });
}
