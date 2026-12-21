import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/screens/product/widgets/product_header_info.dart';
import 'package:ecormmerce_ma/widgets/app_image.dart';
import 'package:ecormmerce_ma/widgets/app_rating_stars.dart';
import 'package:ecormmerce_ma/widgets/product_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_app_dependencies.dart';

void main() {
  group('Rating Feature Tests', () {
    test('FakeReviewRepository computes average rating and review count', () async {
      final repo = FakeReviewRepository();

      await repo.createReview(9999, rating: 5.0, title: 'Great');
      var summary = await repo.getRatingSummary(9999);
      expect(summary.averageRating, 5.0);
      expect(summary.reviewCount, 1);

      await repo.createReview(9999, rating: 3.0, title: 'Good');
      summary = await repo.getRatingSummary(9999);
      expect(summary.averageRating, 4.0);
      expect(summary.reviewCount, 2);
    });

    testWidgets('AppRatingStars.compact displays rating score and review count', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppRatingStars.compact(rating: 4.8, reviewCount: 120),
          ),
        ),
      );

      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('(120)'), findsOneWidget);
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    });

    testWidgets(
      'AppRatingStars full 5-star view displays all 5 stars and handles interactive taps',
      (tester) async {
        double selectedRating = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AppRatingStars.interactive(
                rating: 3.0,
                onRatingChanged: (val) => selectedRating = val,
              ),
            ),
          ),
        );

        expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
        await tester.tap(find.byIcon(Icons.star_rounded).last);
        await tester.pump();
        expect(selectedRating, 5.0);
      },
    );

    testWidgets('ProductCard displays AppRatingStars and updates when product rating changes', (
      tester,
    ) async {
      final deps = buildFakeAppDependencies();
      final sampleProduct = Product(
        id: 7777,
        title: 'Linen Overshirt',
        brand: 'MA STUDIO',
        category: 'women',
        subcategory: 'shirts',
        price: 150.0,
        originalPrice: 150.0,
        discountPercent: 0,
        rating: 4.0,
        reviewCount: 10,
        isNew: false,
        isFeatured: false,
        description: 'Test item',
        material: 'Linen',
        care: 'Hand wash',
        colors: [],
        sizes: ['S', 'M'],
        images: [],
      );

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 350,
                width: 200,
                child: ProductCard(product: sampleProduct),
              ),
            ),
          ),
        ),
      );

      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('(10)'), findsOneWidget);

      final updatedProduct = sampleProduct.copyWith(
        rating: 4.1,
        userRating: 5.0,
        reviewCount: 11,
      );
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 350,
                width: 200,
                child: ProductCard(product: updatedProduct),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('5.0'), findsOneWidget);
      expect(find.text('(11)'), findsOneWidget);
    });

    testWidgets('ProductHeaderInfo displays user rating on the stars when user has rated', (
      tester,
    ) async {
      final sampleProduct = Product(
        id: 6666,
        title: 'Silk Scarf',
        brand: 'MA STUDIO',
        category: 'women',
        subcategory: 'scarves',
        price: 80.0,
        originalPrice: 80.0,
        discountPercent: 0,
        rating: 4.8,
        reviewCount: 20,
        userRating: 2.0,
        isNew: false,
        isFeatured: false,
        description: 'Luxury scarf',
        material: 'Silk',
        care: 'Dry clean',
        colors: [],
        sizes: ['One Size'],
        images: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProductHeaderInfo(product: sampleProduct),
          ),
        ),
      );

      expect(find.text('2.0'), findsOneWidget);
      expect(find.text('(20 reviews)'), findsOneWidget);
    });

    testWidgets('ProductCard keeps its original image untouched when rated', (
      tester,
    ) async {
      final deps = buildFakeAppDependencies();
      final blazerProduct = Product(
        id: 5555,
        title: 'Structured Wool Blazer',
        brand: 'MA STUDIO',
        category: 'women',
        subcategory: 'w_coats',
        price: 289.0,
        originalPrice: 385.0,
        discountPercent: 25,
        rating: 4.9,
        reviewCount: 128,
        isNew: true,
        isFeatured: true,
        description: 'Tailored blazer',
        material: 'Virgin Wool',
        care: 'Dry clean',
        colors: [],
        sizes: ['M'],
        images: ['assets/images/products/product1.jpg'],
      );

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 350,
                width: 200,
                child: ProductCard(product: blazerProduct),
              ),
            ),
          ),
        ),
      );

      final appImageFinder = find.byType(AppImage);
      expect(appImageFinder, findsOneWidget);
      AppImage appImage = tester.widget(appImageFinder);
      expect(appImage.imagePath, 'assets/images/products/product1.jpg');

      final ratedProduct = blazerProduct.copyWith(
        userRating: 3.0,
        reviewCount: 129,
      );
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 350,
                width: 200,
                child: ProductCard(product: ratedProduct),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('3.0'), findsOneWidget);
      expect(find.text('(129)'), findsOneWidget);

      appImage = tester.widget(appImageFinder);
      expect(appImage.imagePath, 'assets/images/products/product1.jpg');
    });
  });
}
