import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/category_item.dart';
import '../models/department_taxonomy.dart';
import '../models/storefront_models.dart';

abstract class StorefrontRepository {
  Future<List<StoreBanner>> getBanners();
  Future<PublicStoreSettings> getSettings();
  Future<List<DepartmentTaxonomy>> getDepartments();
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  });
  Future<HomePageProducts> getHomePageProducts({int size = 4});
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  });
}

class RemoteStorefrontRepository implements StorefrontRepository {
  final ApiClient _apiClient;

  RemoteStorefrontRepository(this._apiClient);

  @override
  Future<List<StoreBanner>> getBanners() async {
    final json = await _apiClient.get('/storefront/banners');
    final envelope = SuccessResponse<List<StoreBanner>>.fromJson(
      json,
      (raw) => (raw as List? ?? const [])
          .whereType<Map>()
          .map((e) => StoreBanner.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
    return envelope.payload;
  }

  @override
  Future<PublicStoreSettings> getSettings() async {
    final json = await _apiClient.get('/storefront/settings');
    final envelope = SuccessResponse<PublicStoreSettings>.fromJson(
      json,
      (raw) => PublicStoreSettings.fromJson(
        Map<String, dynamic>.from(raw as Map),
      ),
    );
    return envelope.payload;
  }

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async {
    final json = await _apiClient.get('/catalog/departments');
    final envelope = SuccessResponse<List<DepartmentTaxonomy>>.fromJson(
      json,
      (raw) => (raw as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) => DepartmentTaxonomy.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList(),
    );
    return envelope.payload;
  }

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async {
    final json = await _apiClient.get(
      '/catalog/departments/$departmentId/categories',
    );
    final envelope = SuccessResponse<List<CategoryItem>>.fromJson(
      json,
      (raw) => (raw as List? ?? const [])
          .whereType<Map>()
          .map(
            (e) => CategoryItem.fromJson(
              Map<String, dynamic>.from(e),
              department: departmentSlug,
            ),
          )
          .toList(),
    );
    return envelope.payload;
  }

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async {
    final json = await _apiClient.get(
      '/catalog/products/homepage',
      queryParameters: {'size': size},
    );
    final envelope = SuccessResponse<HomePageProducts>.fromJson(
      json,
      (raw) => HomePageProducts.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async {
    final json = await _apiClient.get(
      '/catalog/departments/$departmentId/products',
      queryParameters: {'size': size},
    );
    final envelope = SuccessResponse<DepartmentProducts>.fromJson(
      json,
      (raw) =>
          DepartmentProducts.fromJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }
}
