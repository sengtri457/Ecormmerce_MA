import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_content.dart';
import 'package:ecormmerce_ma/screens/catalog/widgets/catalog_toolbar.dart';
import 'package:ecormmerce_ma/screens/category/widgets/category_pillar_card.dart';
import 'package:ecormmerce_ma/screens/category/widgets/category_pillars_grid.dart';
import 'package:ecormmerce_ma/screens/home/widgets/home_hero_carousel.dart';
import 'package:ecormmerce_ma/widgets/app_rating_stars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpAndSettle();
  }

  testWidgets('a category without a photo is a plain card with dark text', (
    tester,
  ) async {
    await pump(
      tester,
      CategoryPillarCard(
        category: const CategoryItem(
          id: 'c1',
          name: 'Shoes',
          subcategories: [],
        ),
        onTap: () {},
        onSubcategoryTap: (_) {},
      ),
    );

    expect(find.byIcon(Icons.image_outlined), findsNothing);
    for (final label in ['Shoes', 'View all']) {
      expect(
        tester.widget<Text>(find.text(label)).style?.color,
        AppColors.textPrimary,
      );
    }
  });

  testWidgets('the category grid shows the same plain card without a photo', (
    tester,
  ) async {
    await pump(
      tester,
      CategoryPillarsGrid(
        categories: const [
          CategoryItem(id: 'c1', name: 'Shoes', subcategories: []),
        ],
        onCategoryTap: (_) {},
        onNewInTap: () {},
      ),
    );

    Color? color(String label) =>
        tester.widget<Text>(find.text(label)).style?.color;
    expect(find.byIcon(Icons.image_outlined), findsNothing);
    expect(color('Shoes'), AppColors.textPrimary);
    expect(color('New in'), AppColors.white);
  });

  testWidgets('a home slide whose photo fails keeps its text on plain dark', (
    tester,
  ) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await pump(
      tester,
      HomeHeroCarousel(
        controller: controller,
        slides: const [
          HeroBannerSlide(
            title: 'Winter archive',
            subtitle: 'Now live',
            image: 'assets/images/missing.png',
            isAsset: true,
            fallback: '',
            cta: 'Shop now',
            category: '',
          ),
        ],
        currentIndex: 0,
        onPageChanged: (_) {},
        onSlideTap: (_) {},
      ),
    );

    expect(find.text('Winter archive'), findsOneWidget);
    expect(find.byIcon(Icons.image_outlined), findsNothing);
  });

  testWidgets('counts of one are singular', (tester) async {
    await pump(
      tester,
      Column(
        children: [
          const AppRatingStars(rating: 5, reviewCount: 1, showLabel: true),
          CatalogToolbar(
            itemCount: 1,
            isGridView: true,
            onToggleView: () {},
            onOpenFilter: () {},
          ),
        ],
      ),
    );

    expect(find.text('(1 review)'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
  });
}
