import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/widgets/app_image.dart';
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
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('For you'), findsOneWidget);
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
          child: MaterialApp(home: const HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('For you'), findsNothing);
      expect(find.text('Exclusive offers'), findsOneWidget);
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
      expect(find.text('Style with'), findsOneWidget);
      expect(find.text('Cashmere Knit Sweater'), findsOneWidget);

      // Add a size to the bag for ADD_TO_BAG attribution
      await tester.tap(find.textContaining('Add to bag'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to bag'));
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

      // The confirmation covers the end of the page until it times out.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Tap similar product tracks CLICK -> opens its detail screen
      final similarTitle = find.text('Cashmere Knit Sweater');
      await tester.ensureVisible(similarTitle);
      await tester.pumpAndSettle();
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

      expect(find.text('Style with'), findsNothing);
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

      expect(find.text('Complete your look'), findsOneWidget);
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

    testWidgets('photos keep one height when only some items have a reason', (
      tester,
    ) async {
      configureViewport(tester);
      final harness = buildFakeAppHarness(signedIn: true);
      final deps = harness.dependencies;
      final products = harness.catalogRepo.products;
      harness.recommendationRepo.crossSellOverride = [
        for (final (i, reason) in ['Complete your look', 'Popular'].indexed)
          RecommendedProductItem(
            product: products[i],
            reason: reason,
            score: 1,
            strategy: RecommendationStrategy.complementary,
          ),
      ];
      await deps.cartController.addItem(variantId: 'var-101-m', quantity: 1);
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: ShoppingBagScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Popular'), findsOneWidget);
      final rail = find.ancestor(
        of: find.text('Popular'),
        matching: find.byType(ListView),
      );
      final photos = find.descendant(of: rail, matching: find.byType(AppImage));
      expect(photos, findsNWidgets(2));
      expect(tester.getSize(photos.at(0)), tester.getSize(photos.at(1)));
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

      expect(find.text('Complete your look'), findsNothing);
      expect(find.text('Structured Wool Blazer'), findsWidgets);
    });
  });
}
