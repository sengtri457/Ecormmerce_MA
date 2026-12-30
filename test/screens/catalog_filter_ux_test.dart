import 'package:ecormmerce_ma/controllers/catalog_controller.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/subcategory.dart';
import 'package:ecormmerce_ma/screens/catalog/filter_bottom_sheet.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/widgets/catalog_empty_state.dart';
import 'package:ecormmerce_ma/screens/catalog/widgets/catalog_toolbar.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _subs = [
  Subcategory(id: 'sub-dresses', name: 'Dresses'),
  Subcategory(id: 'sub-boots', name: 'Boots'),
  Subcategory(id: 'sub-boots-2', name: 'Boots'),
];

void main() {
  late FakeAppHarness harness;

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    List<Product>? products,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    harness = buildFakeAppHarness(products: products);
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool searchHasFocus(WidgetTester tester) => tester
      .state<EditableTextState>(find.byType(EditableText))
      .widget
      .focusNode
      .hasFocus;

  Future<void> applySort(WidgetTester tester, String label) async {
    await tester.tap(find.textContaining('Filter').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(FilterBottomSheet),
        matching: find.text(label),
      ),
    );
    await tester.ensureVisible(find.text('Apply filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
  }

  Future<void> removeFilter(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.byTooltip(label));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  group('Search', () {
    testWidgets('is focused only when asked for', (tester) async {
      await pump(tester, const ProductListScreen());
      expect(searchHasFocus(tester), isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await pump(tester, const ProductListScreen(autofocusSearch: true));
      expect(searchHasFocus(tester), isTrue);
    });

    testWidgets('is focused when opened from the Home search icon', (
      tester,
    ) async {
      await pump(tester, const HomeScreen());
      await tester.tap(find.byIcon(Icons.search).first);
      await tester.pumpAndSettle();
      expect(find.byType(ProductListScreen), findsOneWidget);
      expect(searchHasFocus(tester), isTrue);
    });

    testWidgets('loses focus when the shopper touches the results', (
      tester,
    ) async {
      await pump(tester, const ProductListScreen(autofocusSearch: true));
      expect(searchHasFocus(tester), isTrue);
      await tester.tap(find.textContaining('items'));
      await tester.pumpAndSettle();
      expect(searchHasFocus(tester), isFalse);
    });
  });

  group('Search text and results stay together', () {
    testWidgets('when a filter changes right after typing or clearing', (
      tester,
    ) async {
      await pump(tester, const ProductListScreen(subcategories: _subs));
      await tester.enterText(find.byType(TextField), 'blazer');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Dresses'));
      await tester.pumpAndSettle();
      expect(harness.catalogRepo.lastQuery!.searchTerm, 'blazer');

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      expect(harness.catalogRepo.lastQuery!.searchTerm, isNull);
    });

    testWidgets('when a search fails', (tester) async {
      await pump(tester, const ProductListScreen());
      expect(find.text('0 items'), findsNothing);
      harness.catalogRepo.failProducts = true;
      await tester.enterText(find.byType(TextField), 'blazer');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load products'), findsOneWidget);
      expect(find.text('0 items'), findsOneWidget);
    });

    test('when more products are asked for before the search runs', () async {
      final repo = FakeCatalogRepository()..hasNextPage = true;
      final controller = CatalogController(repo);
      addTearDown(controller.dispose);
      await controller.initialize();

      controller.onSearchChanged('blazer');
      await controller.loadMore();
      expect(repo.productRequests, 1);
    });
  });

  group('A failed refresh', () {
    testWidgets('says so and keeps the products', (tester) async {
      await pump(tester, const ProductListScreen());
      harness.catalogRepo.failProducts = true;
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('Service unavailable'), findsOneWidget);
      expect(find.text('Unable to load products'), findsNothing);
    });

    test('does not load the same pages again', () async {
      final repo = FakeCatalogRepository()..hasNextPage = true;
      final controller = CatalogController(repo);
      addTearDown(controller.dispose);
      await controller.initialize();
      await controller.loadMore();

      repo.failProducts = true;
      await controller.loadInitial();
      repo.failProducts = false;
      await controller.loadMore();
      expect(repo.lastQuery!.page, 2);
    });
  });

  testWidgets('A category picked on the Category tab is named on the list', (
    tester,
  ) async {
    await pump(tester, const CategoryScreen());
    await harness.dependencies.storefrontController.bootstrap();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune_outlined));
    await tester.pumpAndSettle();
    final sheet = tester.widget<FilterBottomSheet>(
      find.byType(FilterBottomSheet),
    );
    final category = sheet.availableCategories!.first;
    await tester.tap(
      find.descendant(
        of: find.byType(FilterBottomSheet),
        matching: find.text(category),
      ),
    );
    await tester.ensureVisible(find.text('Apply filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(harness.catalogRepo.lastQuery!.categoryId, isNotNull);
    expect(
      tester
          .widget<ProductListScreen>(find.byType(ProductListScreen))
          .categoryTitle,
      endsWith(category),
    );
  });

  group('Filters', () {
    testWidgets('sorting keeps the tapped subcategory', (tester) async {
      await pump(tester, const ProductListScreen(subcategories: _subs));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Dresses'));
      await tester.pumpAndSettle();

      await applySort(tester, 'Price: Low to High');
      final query = harness.catalogRepo.lastQuery!;
      expect(query.sort, CatalogSortOption.priceLowToHigh);
      expect(query.subcategoryId, 'sub-dresses');
    });

    testWidgets('sorting keeps the right one of two same-named subcategories', (
      tester,
    ) async {
      await pump(
        tester,
        const ProductListScreen(
          subcategories: _subs,
          subcategoryId: 'sub-boots-2',
        ),
      );
      await applySort(tester, 'Price: Low to High');
      expect(harness.catalogRepo.lastQuery!.subcategoryId, 'sub-boots-2');
    });

    testWidgets('are counted and can be removed one at a time', (tester) async {
      await pump(
        tester,
        const ProductListScreen(
          subcategories: _subs,
          subcategoryId: 'sub-dresses',
          initialPriceRange: RangeValues(50, 500),
          initialSizes: ['M'],
          initialSort: CatalogSortOption.priceLowToHigh,
        ),
      );
      expect(find.text('Filter (4)'), findsOneWidget);
      expect(find.text(r'$50 – $500'), findsOneWidget);

      await removeFilter(tester, 'Remove Size M');
      expect(find.text('Filter (3)'), findsOneWidget);
      var query = harness.catalogRepo.lastQuery!;
      expect(query.sizes, isEmpty);
      expect(query.maxPrice, 500);
      expect(query.subcategoryId, 'sub-dresses');

      await removeFilter(tester, 'Remove Dresses');
      await removeFilter(tester, r'Remove $50 – $500');
      await removeFilter(tester, 'Remove Price: Low to High');
      expect(find.text('Filter'), findsOneWidget);
      query = harness.catalogRepo.lastQuery!;
      expect(query.subcategoryId, isNull);
      expect(query.minPrice, isNull);
      expect(query.maxPrice, isNull);
      expect(query.sort, CatalogSortOption.newest);
    });

    testWidgets(r'price goes up to $2000', (tester) async {
      await pump(
        tester,
        const ProductListScreen(initialPriceRange: RangeValues(0, 1500)),
      );
      expect(harness.catalogRepo.lastQuery!.maxPrice, 1500);
      expect(find.text(r'Up to $1500'), findsOneWidget);

      await tester.tap(find.text('Filter (1)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<RangeSlider>(find.byType(RangeSlider)).max, 2000);
      expect(find.text(r'$1500'), findsOneWidget);
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(find.text(r'$2000+'), findsOneWidget);
    });

    testWidgets('do not leave the old products up when the request fails', (
      tester,
    ) async {
      await pump(tester, const ProductListScreen(subcategories: _subs));
      harness.catalogRepo.failProducts = true;
      await tester.tap(find.widgetWithText(ChoiceChip, 'Dresses'));
      await tester.pumpAndSettle();
      expect(find.text('Unable to load products'), findsOneWidget);
    });

    testWidgets('toolbar shows how many are active', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CatalogToolbar(
              itemCount: 3,
              isGridView: true,
              onToggleView: () {},
              onOpenFilter: () {},
              activeFilterCount: 2,
            ),
          ),
        ),
      );
      expect(find.text('Filter (2)'), findsOneWidget);
    });
  });

  group('Empty results', () {
    testWidgets('RESET FILTERS calls back', (tester) async {
      var resets = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CatalogEmptyState(onResetFilters: () => resets++),
          ),
        ),
      );
      await tester.tap(find.text('Reset filters'));
      expect(resets, 1);
    });

    testWidgets('RESET FILTERS clears search and filters, not the category', (
      tester,
    ) async {
      await pump(
        tester,
        const ProductListScreen(
          categoryId: 'cat-1',
          subcategories: _subs,
          subcategoryId: 'sub-dresses',
          initialSizes: ['M'],
        ),
      );
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(find.byType(CatalogEmptyState), findsNothing);
      expect(find.text('zzz'), findsNothing);
      expect(find.text('Filter'), findsOneWidget);
      final query = harness.catalogRepo.lastQuery!;
      expect(query.categoryId, 'cat-1');
      expect(query.subcategoryId, isNull);
      expect(query.sizes, isEmpty);
    });

    testWidgets('with nothing to reset have no reset button', (tester) async {
      await pump(tester, const ProductListScreen(), products: const []);
      expect(find.byType(CatalogEmptyState), findsOneWidget);
      expect(find.text('Reset filters'), findsNothing);
      expect(find.textContaining('resetting filters'), findsNothing);
    });
  });

  testWidgets('Pulling down reloads the grid, the list and empty results', (
    tester,
  ) async {
    Future<void> expectPullReloads(Finder target) async {
      final before = harness.catalogRepo.productRequests;
      await tester.fling(target, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(harness.catalogRepo.productRequests, before + 1);
    }

    await pump(tester, const ProductListScreen());
    await expectPullReloads(find.byType(CustomScrollView));
    await tester.tap(find.byIcon(Icons.view_agenda_outlined));
    await tester.pumpAndSettle();
    await expectPullReloads(find.byType(ListView));

    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, const ProductListScreen(), products: const []);
    await expectPullReloads(find.byType(CatalogEmptyState));
  });

  testWidgets('an empty focused search offers recent and trending terms', (
    tester,
  ) async {
    await pump(tester, const HomeScreen());
    await harness.dependencies.storefrontController.bootstrap();
    harness.dependencies.recentSearchesStore.record('Linen');
    await tester.pumpWidget(
      AppScope(
        dependencies: harness.dependencies,
        child: const MaterialApp(
          home: ProductListScreen(autofocusSearch: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trending'), findsOneWidget);

    await tester.tap(find.text('Linen'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Trending'), findsNothing);
    expect(harness.catalogRepo.lastQuery?.searchTerm, 'Linen');

    await tester.tap(find.byTooltip('Clear search'));
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove Linen'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
  });

  testWidgets('APPLY FILTERS needs no scrolling on a short screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var applied = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => FilterBottomSheet(
                initialPrice: FilterBottomSheet.fullPriceRange,
                onApply: (_, _, _) => applied = true,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(applied, isTrue);
    expect(tester.takeException(), isNull);
  });
}
