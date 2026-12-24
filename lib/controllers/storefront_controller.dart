import 'dart:async';

import 'package:flutter/foundation.dart';
import '../models/category_item.dart';
import '../models/department_taxonomy.dart';
import '../models/storefront_models.dart';
import '../repositories/storefront_repository.dart';

class StorefrontController extends ChangeNotifier {
  final StorefrontRepository _repository;

  Future<void>? _bootstrapInFlight;
  bool _hasLoaded = false;
  bool _isDisposed = false;
  String? _errorMessage;

  List<StoreBanner> _banners = const [];
  PublicStoreSettings _settings = const PublicStoreSettings();
  List<DepartmentTaxonomy> _departments = const [];
  HomePageProducts _homeProducts = const HomePageProducts();
  final Map<String, List<CategoryItem>> _categoriesByDeptId = {};
  final Map<String, DepartmentProducts> _productsByDeptId = {};
  final Set<String> _loadingDeptIds = {};

  StorefrontController(this._repository);

  bool get isBootstrapping => _bootstrapInFlight != null;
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

  bool isLoadingDepartment(String rawSlug) =>
      isBootstrapping ||
      _loadingDeptIds.contains(findDepartmentBySlug(rawSlug)?.id);

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  /// Callers that arrive while a bootstrap is running wait for that one.
  Future<void> bootstrap({bool force = false}) {
    final inFlight = _bootstrapInFlight;
    if (inFlight != null) return inFlight;
    if (_isDisposed || (_hasLoaded && !force)) return Future.value();
    final done = Completer<void>();
    _bootstrapInFlight = done.future;
    return _runBootstrap().whenComplete(done.complete);
  }

  Future<void> _runBootstrap() async {
    _errorMessage = null;
    _safeNotify();

    try {
      final results = await Future.wait([
        _repository.getBanners(),
        _repository.getSettings(),
        _repository.getDepartments(),
        _repository.getHomePageProducts(size: 4),
      ]);
      if (_isDisposed) return;

      _banners = List<StoreBanner>.from(results[0] as List<StoreBanner>)
        ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      _settings = results[1] as PublicStoreSettings;
      _departments = List<DepartmentTaxonomy>.from(
        results[2] as List<DepartmentTaxonomy>,
      )..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
      _homeProducts = results[3] as HomePageProducts;
      _hasLoaded = true;
    } catch (e) {
      if (_isDisposed) return;
      _errorMessage = e.toString();
      if (kDebugMode) {
        debugPrint('[StorefrontController] bootstrap failed: $e');
      }
    } finally {
      _bootstrapInFlight = null;
      _safeNotify();
    }
  }

  Future<void> ensureDepartmentLoaded(
    String rawSlug, {
    bool force = false,
  }) async {
    if (_isDisposed) return;
    if (!_hasLoaded) {
      await bootstrap();
      if (_isDisposed) return;
    }
    final dept = findDepartmentBySlug(rawSlug);
    if (dept == null) return;

    // An empty list is fetched again so RETRY can pick up new categories.
    final needsCats =
        force || (_categoriesByDeptId[dept.id]?.isEmpty ?? true);
    final needsProds = force || !_productsByDeptId.containsKey(dept.id);
    if (!needsCats && !needsProds) return;
    if (!_loadingDeptIds.add(dept.id)) return;
    _errorMessage = null;
    _safeNotify();

    try {
      if (needsCats) {
        final cats = await _repository.getCategoriesByDepartment(
          dept.id,
          departmentSlug: dept.slug,
        );
        if (_isDisposed) return;
        _categoriesByDeptId[dept.id] = cats;
      }
      if (needsProds) {
        final prods = await _repository.getDepartmentProducts(dept.id, size: 4);
        if (_isDisposed) return;
        _productsByDeptId[dept.id] = prods;
      }
    } catch (e) {
      if (_isDisposed) return;
      _errorMessage = e.toString();
      if (kDebugMode) {
        debugPrint('[StorefrontController] ensureDepartmentLoaded($rawSlug) failed: $e');
      }
    } finally {
      _loadingDeptIds.remove(dept.id);
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
