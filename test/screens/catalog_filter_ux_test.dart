import 'package:ecormmerce_ma/controllers/catalog_controller.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/subcategory.dart';
import 'package:ecormmerce_ma/screens/catalog/filter_bottom_sheet.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/widgets/catalog_empty_state.dart';
import 'package:ecormmerce_ma/screens/catalog/widgets/catalog_toolbar.dart';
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
    await tester.tap(find.textContaining('FILTER').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(FilterBottomSheet),
        matching: find.text(label),
      ),
    );
    await tester.ensureVisible(find.text('APPLY FILTERS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('APPLY FILTERS'));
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
      await pump(tester, HomeScreen(onNavigateTab: (_) {}));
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
      await tester.tap(find.textContaining('ITEMS'));
      await tester.pumpAndSettle();
      expect(searchHasFocus(tester), isFalse);
    });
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
          initialSize: 'M',
          initialSort: CatalogSortOption.priceLowToHigh,
        ),
      );
      expect(find.text('FILTER (4)'), findsOneWidget);
      expect(find.text(r'$50 – $500'), findsOneWidget);

      await removeFilter(tester, 'Remove Size M');
      expect(find.text('FILTER (3)'), findsOneWidget);
      var query = harness.catalogRepo.lastQuery!;
      expect(query.sizes, isEmpty);
      expect(query.maxPrice, 500);
      expect(query.subcategoryId, 'sub-dresses');

      await removeFilter(tester, 'Remove Dresses');
      await removeFilter(tester, r'Remove $50 – $500');
      await removeFilter(tester, 'Remove Price: Low to High');
      expect(find.text('FILTER'), findsOneWidget);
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

      await tester.tap(find.text('FILTER (1)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<RangeSlider>(find.byType(RangeSlider)).max, 2000);
      expect(find.text(r'$1500'), findsOneWidget);
      await tester.tap(find.text('RESET'));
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
      expect(find.text('UNABLE TO LOAD PRODUCTS'), findsOneWidget);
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
      expect(find.text('FILTER (2)'), findsOneWidget);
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
      await tester.tap(find.text('RESET FILTERS'));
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
          initialSize: 'M',
        ),
      );
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      await tester.tap(find.text('RESET FILTERS'));
      await tester.pumpAndSettle();
      expect(find.byType(CatalogEmptyState), findsNothing);
      expect(find.text('zzz'), findsNothing);
      expect(find.text('FILTER'), findsOneWidget);
      final query = harness.catalogRepo.lastQuery!;
      expect(query.categoryId, 'cat-1');
      expect(query.subcategoryId, isNull);
      expect(query.sizes, isEmpty);
    });

    testWidgets('with nothing to reset have no reset button', (tester) async {
      await pump(tester, const ProductListScreen(), products: const []);
      expect(find.byType(CatalogEmptyState), findsOneWidget);
      expect(find.text('RESET FILTERS'), findsNothing);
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
}
