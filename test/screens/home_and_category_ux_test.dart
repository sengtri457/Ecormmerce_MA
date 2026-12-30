import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:ecormmerce_ma/screens/category/widgets/category_pillar_card.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/home/widgets/category_horizontal_list.dart';
import 'package:ecormmerce_ma/screens/home/widgets/department_category_grid.dart';
import 'package:ecormmerce_ma/screens/home/widgets/department_tab_bar.dart';
import 'package:ecormmerce_ma/screens/home/widgets/home_hero_carousel.dart';
import 'package:ecormmerce_ma/screens/home/widgets/home_section_header.dart';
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
    await harness.dependencies.storefrontController.bootstrap();
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpHome(WidgetTester tester) =>
      pumpScreen(tester, const HomeScreen());

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  final womenTab = find.descendant(
    of: find.byType(DepartmentTabBar),
    matching: find.text('Women'),
  );

  Finder headerAction(String title) => find.descendant(
    of: find.widgetWithText(HomeSectionHeader, title),
    matching: find.byType(InkWell),
  );

  group('Home', () {
    testWidgets('a department banner opens that department', (tester) async {
      harness.storefrontRepo.banners = const [
        StoreBanner(
          id: 'b-men',
          title: 'MENS TAILORING',
          imageUrl: '',
          linkType: 'DEPARTMENT',
          linkTarget: 'men',
        ),
      ];
      await pumpHome(tester);

      await tester.tap(find.text('MENS TAILORING'));
      await tester.pumpAndSettle();

      expect(harness.catalogRepo.lastQuery?.departmentId, 'dept-men');
    });

    testWidgets('EXCLUSIVE OFFERS opens featured products', (tester) async {
      await pumpHome(tester);

      await tapVisible(tester, headerAction('Exclusive offers'));

      expect(harness.catalogRepo.lastQuery?.isFeatured, isTrue);
    });

    testWidgets('NEW IN opens new products of that department', (tester) async {
      await pumpHome(tester);
      await tester.tap(womenTab);
      await tester.pumpAndSettle();

      await tapVisible(tester, headerAction('New in Women'));

      expect(harness.catalogRepo.lastQuery?.isNew, isTrue);
      expect(harness.catalogRepo.lastQuery?.departmentId, 'dept-women');
    });

    testWidgets('TRENDING opens featured products of that department', (
      tester,
    ) async {
      await pumpHome(tester);
      await tester.tap(womenTab);
      await tester.pumpAndSettle();

      await tapVisible(tester, headerAction('Trending in Women'));

      expect(harness.catalogRepo.lastQuery?.isFeatured, isTrue);
      expect(harness.catalogRepo.lastQuery?.departmentId, 'dept-women');
    });

    testWidgets('category tiles open the live category', (tester) async {
      await pumpHome(tester);
      await tester.tap(womenTab);
      await tester.pumpAndSettle();

      await tapVisible(
        tester,
        find.byKey(const ValueKey('tile-cat-women-shoes')),
      );

      expect(harness.catalogRepo.lastQuery?.departmentId, 'dept-women');
      expect(harness.catalogRepo.lastQuery?.categoryId, 'cat-women-shoes');
    });

    testWidgets('Home tab tiles open live departments', (tester) async {
      await pumpHome(tester);

      await tapVisible(tester, find.byKey(const ValueKey('tile-dept-kids')));

      expect(harness.catalogRepo.lastQuery?.departmentId, 'dept-kids');
      expect(harness.catalogRepo.lastQuery?.categoryId, isNull);
    });

    testWidgets('shortcuts filter by the live subcategory id', (tester) async {
      await pumpHome(tester);
      await tester.tap(womenTab);
      await tester.pumpAndSettle();

      await tapVisible(tester, find.text('Coats'));

      expect(harness.catalogRepo.lastQuery?.subcategoryId, 'sub-women-coats');
    });

    testWidgets('switching department does not claim it is empty', (
      tester,
    ) async {
      await pumpHome(tester);
      final gate = harness.storefrontRepo.departmentProductsGate =
          Completer<void>();

      await tester.tap(womenTab);
      await tester.pump();
      await tester.pump();
      expect(
        find.text('No products available in this collection yet.'),
        findsNothing,
      );

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('New in Women'), findsOneWidget);
    });

    testWidgets('pull to refresh reloads the Home tab', (tester) async {
      await pumpHome(tester);
      expect(harness.storefrontRepo.homeProductRequests, 1);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(harness.storefrontRepo.homeProductRequests, 2);
    });

    testWidgets('pull to refresh reloads the open department', (tester) async {
      await pumpHome(tester);
      await tester.tap(womenTab);
      await tester.pumpAndSettle();
      expect(harness.storefrontRepo.departmentProductRequests, 1);

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(harness.storefrontRepo.departmentProductRequests, 2);
    });

    testWidgets('View all is not repeated as Shop Now', (tester) async {
      await pumpHome(tester);
      expect(find.text('Shop Now'), findsNothing);
    });

    testWidgets('the hero fills the width behind the store name', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(
        tester.getRect(find.byType(HomeHeroCarousel)).size,
        const Size(390, 390 * 1.05),
      );
      expect(tester.getTopLeft(find.byType(HomeHeroCarousel)), Offset.zero);
      expect(
        tester.widget<Text>(find.text('ClothesDev').first).style!.color,
        AppColors.white,
      );

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('ClothesDev').first).style!.color,
        AppColors.black,
      );
    });

    testWidgets('the bar shows search once the search field is gone', (
      tester,
    ) async {
      await pumpHome(tester);
      expect(find.byTooltip('Search'), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Search'), findsOneWidget);
    });

    testWidgets('the search field opens search ready to type', (tester) async {
      await pumpHome(tester);
      await tapVisible(tester, find.text('Search clothes or brands'));
      expect(
        tester
            .widget<ProductListScreen>(find.byType(ProductListScreen))
            .autofocusSearch,
        isTrue,
      );
    });

    testWidgets('department tiles open with one tall tile', (tester) async {
      Future<List<Size>> sizesOf(int count) async {
        await tester.pumpWidget(
          MaterialApp(
            home: SingleChildScrollView(
              child: DepartmentCategoryGrid(
                banners: [
                  for (var i = 0; i < count; i++)
                    CategoryBannerItem(
                      id: '$i',
                      title: 'Tile $i',
                      imagePath: '',
                      slug: '$i',
                    ),
                ],
              ),
            ),
          ),
        );
        return [
          for (var i = 0; i < count; i++)
            tester.getSize(find.byKey(ValueKey('tile-$i'))),
        ];
      }

      final three = await sizesOf(3);
      expect(three[0].height, greaterThan(three[1].height * 2));
      expect(three[1], three[2]);

      final two = await sizesOf(2);
      expect(two[0], two[1]);
    });

    testWidgets('a category without a photo shows its first letter', (
      tester,
    ) async {
      await pumpHome(tester);
      await tester.tap(womenTab);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(CategoryHorizontalList),
          matching: find.text('C'),
        ),
        findsWidgets,
      );
    });
  });

  group('Category', () {
    List<CategoryItem> categoriesOf(int count, {int itemCount = 0}) => [
      for (var i = 1; i <= count; i++)
        CategoryItem(
          id: 'cat-$i',
          name: 'Type $i',
          itemCount: itemCount,
          subcategories: const [],
        ),
    ];

    testWidgets('header shows how many categories there are', (tester) async {
      harness.storefrontRepo.categories = categoriesOf(4);
      await pumpScreen(tester, const CategoryScreen());
      expect(find.text('Women · 4 categories'), findsOneWidget);
    });

    testWidgets('header uses the singular for one category', (tester) async {
      harness.storefrontRepo.categories = categoriesOf(1);
      await pumpScreen(tester, const CategoryScreen());
      expect(find.text('Women · 1 category'), findsOneWidget);
    });

    testWidgets('unknown item counts are hidden, not invented', (tester) async {
      harness.storefrontRepo.categories = categoriesOf(2);
      await pumpScreen(tester, const CategoryScreen());
      expect(find.byType(CategoryPillarCard), findsNWidgets(2));
      // No empty strip below the photo when there are no subcategories.
      expect(
        tester.getSize(find.byType(CategoryPillarCard).first).height,
        lessThanOrEqualTo(142 + 20),
      );
      expect(find.textContaining('items'), findsNothing);

      await tester.tap(find.byIcon(Icons.grid_view_sharp));
      await tester.pumpAndSettle();
      expect(find.textContaining('Items'), findsNothing);
    });

    testWidgets('known item counts are shown exactly', (tester) async {
      harness.storefrontRepo.categories = categoriesOf(1, itemCount: 12);
      await pumpScreen(tester, const CategoryScreen());
      expect(find.text('12 items'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.grid_view_sharp));
      await tester.pumpAndSettle();
      expect(find.text('12 items'), findsOneWidget);
    });

    testWidgets('grid view shows every category', (tester) async {
      harness.storefrontRepo.categories = categoriesOf(5);
      await pumpScreen(tester, const CategoryScreen());
      await tester.tap(find.byIcon(Icons.grid_view_sharp));
      await tester.pumpAndSettle();

      expect(find.text('Type 5'), findsOneWidget);
    });

    testWidgets('grid NEW IN opens new products', (tester) async {
      await pumpScreen(tester, const CategoryScreen());
      await tester.tap(find.byIcon(Icons.grid_view_sharp));
      await tester.pumpAndSettle();

      await tapVisible(tester, find.text('New in'));

      expect(harness.catalogRepo.lastQuery?.isNew, isTrue);
      expect(harness.catalogRepo.lastQuery?.departmentId, 'dept-women');
    });
  });
}
