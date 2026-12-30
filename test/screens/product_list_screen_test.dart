import 'package:ecormmerce_ma/controllers/catalog_controller.dart';
import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/subcategory.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _WidgetFakeCatalogRepo implements CatalogRepository {
  @override
  Future<List<String>> getAvailableColors() async => const [];

  final List<CatalogProductQuery> queries = [];
  bool failFirst = false;

  @override
  Future<List<String>> getAvailableSizes() async => const ['XS', 'S', 'M', 'XL'];

  @override
  Future<Product> getProductById(int id) async => Product.fromApiJson({
    'id': id,
    'title': 'Silk Slip Dress',
    'brand': 'MA Atelier',
    'basePrice': 180.0,
  });

  @override
  Future<PaginationResponse<Product>> getProducts(
    CatalogProductQuery query,
  ) async {
    queries.add(query);
    if (failFirst) {
      failFirst = false;
      throw const ApiException(
        statusCode: 503,
        errorCode: 'SERVICE_UNAVAILABLE',
        message: 'Catalog offline',
      );
    }

    return PaginationResponse<Product>(
      statusCode: 200,
      message: 'OK',
      page: 1,
      size: 20,
      totalElements: 1,
      totalPages: 1,
      first: true,
      last: true,
      empty: false,
      hasNext: false,
      hasPrevious: false,
      payload: [
        Product.fromApiJson({
          'id': 102,
          'title': 'Silk Bias Slip Dress',
          'brand': 'MA Atelier',
          'basePrice': 180.0,
          'originalPrice': 200.0,
          'discountPercent': 10,
          'rating': 4.8,
          'reviewCount': 12,
          'isNew': true,
          'isFeatured': true,
        }),
      ],
    );
  }
}

void main() {
  testWidgets('ProductListScreen renders products, applies filter+sort, and retries errors', (
    tester,
  ) async {
    final repo = _WidgetFakeCatalogRepo()..failFirst = true;
    final deps = AppDependencies.createDefault(
      config: AppConfig.resolve(isAndroid: false),
      catalogRepository: repo,
    );

    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: const MaterialApp(
          home: ProductListScreen(
            categorySlug: 'women',
            categoryTitle: 'Women',
            subcategories: [
              Subcategory(id: 'sub-dresses', name: 'Dresses'),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Unable to load products'), findsOneWidget);
    expect(find.text('Catalog offline'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Silk Bias Slip Dress'), findsOneWidget);
    expect(find.text('1 items'), findsOneWidget);

    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();

    expect(find.text('Sort by'), findsOneWidget);
    await tester.tap(find.text('Price: low to high'));
    await tester.tap(find.text('Dresses').last);
    await tester.tap(find.text('XL'));
    await tester.pump();

    await tester.ensureVisible(find.text('Apply filters'));
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    final lastQuery = repo.queries.last;
    expect(lastQuery.sort, CatalogSortOption.priceLowToHigh);
    expect(lastQuery.subcategoryId, 'sub-dresses');
    expect(lastQuery.sizes, ['XL']);
  });
}
