import 'package:ecormmerce_ma/controllers/catalog_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCatalogRepository implements CatalogRepository {
  @override
  Future<List<String>> getAvailableColors() async => const [];

  final List<CatalogProductQuery> recordedQueries = [];
  bool shouldFailNext = false;

  @override
  Future<List<String>> getAvailableSizes() async => const ['S', 'M', 'L'];

  @override
  Future<Product> getProductById(int id) async => Product.fromApiJson({
    'id': id,
    'title': 'Product $id',
    'brand': 'MA Atelier',
    'basePrice': 100.0,
  });

  @override
  Future<PaginationResponse<Product>> getProducts(
    CatalogProductQuery query,
  ) async {
    recordedQueries.add(query);
    if (shouldFailNext) {
      shouldFailNext = false;
      throw const ApiException(
        statusCode: 500,
        errorCode: 'INTERNAL_ERROR',
        message: 'Server unavailable',
      );
    }

    if (query.page == 0) {
      return PaginationResponse<Product>(
        statusCode: 200,
        message: 'OK',
        page: 1,
        size: query.size,
        totalElements: 2,
        totalPages: 2,
        first: true,
        last: false,
        empty: false,
        hasNext: true,
        hasPrevious: false,
        payload: [
          Product.fromApiJson({
            'id': 1,
            'title': 'First Item',
            'brand': 'MA',
            'basePrice': 100.0,
          }),
        ],
      );
    }

    return PaginationResponse<Product>(
      statusCode: 200,
      message: 'OK',
      page: 2,
      size: query.size,
      totalElements: 2,
      totalPages: 2,
      first: false,
      last: true,
      empty: false,
      hasNext: false,
      hasPrevious: true,
      payload: [
        Product.fromApiJson({
          'id': 2,
          'title': 'Second Item',
          'brand': 'MA',
          'basePrice': 150.0,
        }),
      ],
    );
  }
}

void main() {
  group('CatalogController', () {
    test('paginates with 0-based page requests and resets on filter change', () async {
      final repo = _FakeCatalogRepository();
      final controller = CatalogController(repo, searchDebounce: Duration.zero);

      await controller.initialize(
        initialQuery: const CatalogProductQuery(departmentId: 'dept-1'),
      );

      expect(controller.products.map((p) => p.id), [1]);
      expect(controller.hasNext, isTrue);
      expect(controller.availableSizes, ['S', 'M', 'L']);
      expect(repo.recordedQueries.last.page, 0);

      await controller.loadMore();
      expect(controller.products.map((p) => p.id), [1, 2]);
      expect(controller.hasNext, isFalse);
      expect(repo.recordedQueries.last.page, 1);

      await controller.applyFilters(
        minPrice: 50,
        maxPrice: 200,
        sizes: ['M'],
        sort: CatalogSortOption.priceLowToHigh,
      );
      expect(repo.recordedQueries.last.page, 0);
      expect(repo.recordedQueries.last.minPrice, 50);
      expect(repo.recordedQueries.last.maxPrice, 200);
      expect(repo.recordedQueries.last.sizes, ['M']);
      expect(repo.recordedQueries.last.sort, CatalogSortOption.priceLowToHigh);
      expect(controller.products.map((p) => p.id), [1]);
    });

    test('captures errorMessage on failure and recovers via retry()', () async {
      final repo = _FakeCatalogRepository()..shouldFailNext = true;
      final controller = CatalogController(repo, searchDebounce: Duration.zero);

      await controller.initialize();
      expect(controller.errorMessage, 'Server unavailable');
      expect(controller.products, isEmpty);

      await controller.retry();
      expect(controller.errorMessage, isNull);
      expect(controller.products.length, 1);
    });
  });
}
