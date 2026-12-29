import '../core/network/api_client.dart';
import '../core/network/api_envelope.dart';
import '../models/product.dart';

class CatalogProductQuery {
  final String? searchTerm;
  final String? departmentId;
  final String? categoryId;
  final String? subcategoryId;
  final double? minPrice;
  final double? maxPrice;
  final List<String> sizes;
  final List<String> colors;
  final bool inStock;
  final bool? isNew;
  final bool? isFeatured;
  final int page;
  final int size;
  final String sort;

  const CatalogProductQuery({
    this.searchTerm,
    this.departmentId,
    this.categoryId,
    this.subcategoryId,
    this.minPrice,
    this.maxPrice,
    this.sizes = const [],
    this.colors = const [],
    this.inStock = false,
    this.isNew,
    this.isFeatured,
    this.page = 0,
    this.size = 20,
    this.sort = 'createdAt,desc',
  });

  CatalogProductQuery copyWith({
    String? searchTerm,
    bool clearSearchTerm = false,
    String? departmentId,
    bool clearDepartmentId = false,
    String? categoryId,
    bool clearCategoryId = false,
    String? subcategoryId,
    bool clearSubcategoryId = false,
    double? minPrice,
    bool clearMinPrice = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    List<String>? sizes,
    List<String>? colors,
    bool? inStock,
    bool? isNew,
    bool? isFeatured,
    int? page,
    int? size,
    String? sort,
  }) {
    return CatalogProductQuery(
      searchTerm: clearSearchTerm ? null : (searchTerm ?? this.searchTerm),
      departmentId: clearDepartmentId
          ? null
          : (departmentId ?? this.departmentId),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      subcategoryId: clearSubcategoryId
          ? null
          : (subcategoryId ?? this.subcategoryId),
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      sizes: sizes ?? this.sizes,
      colors: colors ?? this.colors,
      inStock: inStock ?? this.inStock,
      isNew: isNew ?? this.isNew,
      isFeatured: isFeatured ?? this.isFeatured,
      page: page ?? this.page,
      size: size ?? this.size,
      sort: sort ?? this.sort,
    );
  }

  Map<String, dynamic> toQueryParameters() {
    return <String, dynamic>{
      if (searchTerm != null && searchTerm!.trim().isNotEmpty)
        'searchTerm': searchTerm!.trim(),
      if (departmentId != null && departmentId!.isNotEmpty)
        'departmentId': departmentId,
      if (categoryId != null && categoryId!.isNotEmpty)
        'categoryId': categoryId,
      if (subcategoryId != null && subcategoryId!.isNotEmpty)
        'subcategoryId': subcategoryId,
      if (minPrice != null) 'minPrice': minPrice,
      if (maxPrice != null) 'maxPrice': maxPrice,
      if (sizes.isNotEmpty) 'sizes': sizes,
      if (colors.isNotEmpty) 'colors': colors,
      if (inStock) 'inStock': true,
      if (isNew != null) 'isNew': isNew,
      if (isFeatured != null) 'isFeatured': isFeatured,
      'page': page,
      'size': size,
      'sort': sort,
    };
  }
}

abstract class CatalogRepository {
  Future<PaginationResponse<Product>> getProducts(CatalogProductQuery query);
  Future<Product> getProductById(int id);
  Future<List<String>> getAvailableSizes();
  Future<List<String>> getAvailableColors();
}

class RemoteCatalogRepository implements CatalogRepository {
  final ApiClient _apiClient;

  RemoteCatalogRepository(this._apiClient);

  @override
  Future<PaginationResponse<Product>> getProducts(
    CatalogProductQuery query,
  ) async {
    final json = await _apiClient.get(
      '/catalog/products',
      queryParameters: query.toQueryParameters(),
    );
    return PaginationResponse<Product>.fromJson(
      json,
      (item) => Product.fromApiJson(Map<String, dynamic>.from(item as Map)),
    );
  }

  @override
  Future<Product> getProductById(int id) async {
    final json = await _apiClient.get('/catalog/products/$id');
    final envelope = SuccessResponse<Product>.fromJson(
      json,
      (raw) => Product.fromApiJson(Map<String, dynamic>.from(raw as Map)),
    );
    return envelope.payload;
  }

  @override
  Future<List<String>> getAvailableSizes() => _getNames('/catalog/sizes');

  @override
  Future<List<String>> getAvailableColors() => _getNames('/catalog/colors');

  Future<List<String>> _getNames(String path) async {
    final json = await _apiClient.get(path);
    final envelope = SuccessResponse<List<String>>.fromJson(
      json,
      (raw) => (raw as List? ?? const [])
          .map((e) => e.toString())
          .where((s) => s.isNotEmpty)
          .toList(),
    );
    return envelope.payload;
  }
}
