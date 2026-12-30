import 'package:ecormmerce_ma/controllers/storefront_controller.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStorefrontRepo implements StorefrontRepository {
  String? lastLoadedDeptId;

  @override
  Future<List<StoreBanner>> getBanners() async => const [
    StoreBanner(
      id: 'b-1',
      title: 'Atelier Edit',
      imageUrl: 'https://cdn.example.com/b1.jpg',
      displayOrder: 1,
    ),
  ];

  @override
  Future<PublicStoreSettings> getSettings() async =>
      const PublicStoreSettings(storeName: 'MA Atelier');

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async => const [
    DepartmentTaxonomy(
      id: 'uuid-women',
      name: 'Women',
      slug: 'women',
      displayOrder: 1,
      categories: [],
    ),
    DepartmentTaxonomy(
      id: 'uuid-acc',
      name: 'Accessories',
      slug: 'accessories',
      displayOrder: 4,
      categories: [],
    ),
  ];

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async {
    lastLoadedDeptId = departmentId;
    return [
      CategoryItem(
        id: 'cat-1',
        department: departmentSlug,
        name: 'Bags & Leather',
        slug: 'bags-leather',
        subcategories: const [],
      ),
    ];
  }

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async =>
      HomePageProducts(
        exclusiveProducts: [
          Product.fromApiJson({
            'id': 1,
            'title': 'Cashmere Coat',
            'brand': 'MA Atelier',
            'basePrice': 250.0,
          }),
        ],
      );

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async => DepartmentProducts(
    newProducts: [
      Product.fromApiJson({
        'id': 2,
        'title': 'Noir Tote',
        'brand': 'MA Atelier',
        'basePrice': 240.0,
      }),
    ],
  );
}

void main() {
  group('StorefrontController', () {
    test('normalizes accessory slug to seeded accessories department', () {
      expect(
        StorefrontController.normalizeDepartmentSlug('accessory'),
        'accessories',
      );
      expect(
        StorefrontController.normalizeDepartmentSlug('ACCESSORIES'),
        'accessories',
      );
    });

    test('bootstrap loads CMS data and ensureDepartmentLoaded resolves UUID', () async {
      final repo = _FakeStorefrontRepo();
      final controller = StorefrontController(repo);

      await controller.bootstrap();
      expect(controller.hasLoaded, isTrue);
      expect(controller.banners.single.title, 'Atelier Edit');
      expect(controller.homeProducts.exclusiveProducts.single.title, 'Cashmere Coat');

      await controller.ensureDepartmentLoaded('accessory');
      expect(repo.lastLoadedDeptId, 'uuid-acc');
      expect(
        controller.categoriesForDepartmentSlug('accessory').single.name,
        'Bags & Leather',
      );
      expect(
        controller.productsForDepartmentSlug('accessory')?.newProducts.single.title,
        'Noir Tote',
      );
    });
  });
}
