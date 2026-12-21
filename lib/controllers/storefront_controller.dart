import 'package:flutter/foundation.dart';
import '../models/category_item.dart';
import '../models/department_taxonomy.dart';
import '../models/storefront_models.dart';
import '../repositories/storefront_repository.dart';

class StorefrontController extends ChangeNotifier {
  final StorefrontRepository _repository;

  bool _isBootstrapping = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  List<StoreBanner> _banners = const [];
  PublicStoreSettings _settings = const PublicStoreSettings();
  List<DepartmentTaxonomy> _departments = const [];
  HomePageProducts _homeProducts = const HomePageProducts();
  final Map<String, List<CategoryItem>> _categoriesByDeptId = {};
  final Map<String, DepartmentProducts> _productsByDeptId = {};

  StorefrontController(this._repository);

  bool get isBootstrapping => _isBootstrapping;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  List<StoreBanner> get banners => _banners;
  PublicStoreSettings get settings => _settings;
  List<DepartmentTaxonomy> get departments => _departments;
  HomePageProducts get homeProducts => _homeProducts;

  static String normalizeDepartmentSlug(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'accessory' || lower == 'beauty') {
      return 'accessories';
    }
    return lower;
  }

  DepartmentTaxonomy? findDepartmentBySlug(String rawSlug) {
    final target = normalizeDepartmentSlug(rawSlug);
    for (final dept in _departments) {
      if (normalizeDepartmentSlug(dept.slug) == target ||
          normalizeDepartmentSlug(dept.name) == target) {
        return dept;
      }
    }
    return null;
  }

  List<CategoryItem> categoriesForDepartmentSlug(String rawSlug) {
    final dept = findDepartmentBySlug(rawSlug);
    if (dept == null) return const [];
    return _categoriesByDeptId[dept.id] ?? dept.categories;
  }

  DepartmentProducts? productsForDepartmentSlug(String rawSlug) {
    final dept = findDepartmentBySlug(rawSlug);
    if (dept == null) return null;
    return _productsByDeptId[dept.id];
  }

  Future<void> bootstrap({bool force = false}) async {
    if (_isBootstrapping || (_hasLoaded && !force)) return;
    _isBootstrapping = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.getBanners(),
        _repository.getSettings(),
        _repository.getDepartments(),
        _repository.getHomePageProducts(size: 4),
      ]);

      _banners = List<StoreBanner>.from(results[0] as List<StoreBanner>)
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      _settings = results[1] as PublicStoreSettings;
      _departments = List<DepartmentTaxonomy>.from(
        results[2] as List<DepartmentTaxonomy>,
      )..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      _homeProducts = results[3] as HomePageProducts;
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e.toString();
      if (kDebugMode) {
        debugPrint('[StorefrontController] bootstrap failed: $e');
      }
    } finally {
      _isBootstrapping = false;
      notifyListeners();
    }
  }

  Future<void> ensureDepartmentLoaded(String rawSlug) async {
    if (!_hasLoaded) {
      await bootstrap();
    }
    final dept = findDepartmentBySlug(rawSlug);
    if (dept == null) return;

    final needsCats = !_categoriesByDeptId.containsKey(dept.id);
    final needsProds = !_productsByDeptId.containsKey(dept.id);
    if (!needsCats && !needsProds) return;

    try {
      if (needsCats) {
        _categoriesByDeptId[dept.id] = await _repository
            .getCategoriesByDepartment(dept.id, departmentSlug: dept.slug);
      }
      if (needsProds) {
        _productsByDeptId[dept.id] = await _repository.getDepartmentProducts(
          dept.id,
          size: 4,
        );
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      if (kDebugMode) {
        debugPrint('[StorefrontController] ensureDepartmentLoaded($rawSlug) failed: $e');
      }
      notifyListeners();
    }
  }
}
