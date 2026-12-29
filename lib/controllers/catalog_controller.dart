import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/product.dart';
import '../repositories/catalog_repository.dart';

class CatalogSortOption {
  final String value;
  final String label;

  const CatalogSortOption(this.value, this.label);

  static const String newest = 'createdAt,desc';
  static const String priceLowToHigh = 'basePrice,asc';
  static const String priceHighToLow = 'basePrice,desc';
  static const String topRated = 'rating,desc';

  static const List<CatalogSortOption> values = [
    CatalogSortOption(newest, 'Newest'),
    CatalogSortOption(priceLowToHigh, 'Price: Low to High'),
    CatalogSortOption(priceHighToLow, 'Price: High to Low'),
    CatalogSortOption(topRated, 'Top Rated'),
  ];
}

class CatalogController extends ChangeNotifier {
  final CatalogRepository _repository;
  final Duration searchDebounce;

  Timer? _debounceTimer;
  List<Product> _products = const [];
  List<String> _availableSizes = const ['XS', 'S', 'M', 'L', 'XL'];
  List<String> _availableColors = const [];
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasNext = false;
  int _nextPage = 0;
  int _totalElements = 0;
  String? _errorMessage;
  String? _loadMoreError;
  CatalogProductQuery _query = const CatalogProductQuery();
  // Monotonic token: any response whose token != _requestGeneration is stale
  // (query changed while it was in flight) and must be discarded.
  int _requestGeneration = 0;
  bool _isDisposed = false;

  CatalogController(
    this._repository, {
    this.searchDebounce = const Duration(milliseconds: 350),
  });

  List<Product> get products => _products;
  List<String> get availableSizes => _availableSizes;

  /// Empty until loaded, and when they could not be loaded.
  List<String> get availableColors => _availableColors;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasNext => _hasNext;
  int get nextPage => _nextPage;
  int get totalElements => _totalElements;
  String? get errorMessage => _errorMessage;

  /// Why the next page did not load. Scrolling does not retry it.
  String? get loadMoreError => _loadMoreError;
  CatalogProductQuery get query => _query;

  Future<void> initialize({CatalogProductQuery? initialQuery}) async {
    if (initialQuery != null) {
      _query = initialQuery.copyWith(page: 0);
    }
    await Future.wait([
      loadInitial(),
      _loadSizesSafely(),
      _loadColorsSafely(),
    ]);
  }

  Future<void> _loadSizesSafely() async {
    try {
      final sizes = await _repository.getAvailableSizes();
      if (sizes.isNotEmpty) {
        _availableSizes = sizes;
        _safeNotify();
      }
    } catch (_) {
      // Keep default size chips if size endpoint fails.
    }
  }

  Future<void> _loadColorsSafely() async {
    try {
      _availableColors = await _repository.getAvailableColors();
      _safeNotify();
    } catch (_) {
      // Without colors the filter sheet leaves that section out.
    }
  }

  Future<void> loadInitial() async {
    final generation = ++_requestGeneration;
    _isLoading = true;
    _isLoadingMore = false;
    _loadMoreError = null;
    _errorMessage = null;
    _safeNotify();

    try {
      final pageQuery = _query.copyWith(page: 0);
      final response = await _repository.getProducts(pageQuery);
      if (generation != _requestGeneration) return;
      _products = List<Product>.from(response.payload);
      _hasNext = response.hasNext;
      _nextPage = 1;
      _totalElements = response.totalElements;
    } catch (e) {
      if (generation != _requestGeneration) return;
      _errorMessage = _formatError(e);
    } finally {
      if (generation == _requestGeneration) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadMore() async {
    if (!_hasNext || _isLoading || _isLoadingMore) return;
    // A new search is about to replace this list.
    if (_debounceTimer?.isActive ?? false) return;
    final generation = _requestGeneration;
    _isLoadingMore = true;
    _loadMoreError = null;
    _safeNotify();

    try {
      final pageQuery = _query.copyWith(page: _nextPage);
      final response = await _repository.getProducts(pageQuery);
      if (generation != _requestGeneration) return;
      final existingIds = _products.map((p) => p.id).toSet();
      final nextItems = response.payload
          .where((p) => !existingIds.contains(p.id))
          .toList();
      _products = [..._products, ...nextItems];
      _hasNext = response.hasNext;
      _nextPage += 1;
      _totalElements = response.totalElements;
    } catch (e) {
      if (generation != _requestGeneration) return;
      _loadMoreError = _formatError(e);
    } finally {
      if (generation == _requestGeneration) {
        _isLoadingMore = false;
        _safeNotify();
      }
    }
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void onSearchChanged(String term) {
    _debounceTimer?.cancel();
    final normalized = term.trim();
    // Only the request waits, so a filter change meanwhile keeps this term.
    _query = _query.copyWith(
      searchTerm: normalized.isEmpty ? null : normalized,
      clearSearchTerm: normalized.isEmpty,
      page: 0,
    );
    if (searchDebounce == Duration.zero) {
      _loadNewQuery();
      return;
    }
    _debounceTimer = Timer(searchDebounce, _loadNewQuery);
  }

  /// Drops the old results first: they don't match, even if this load fails.
  Future<void> _loadNewQuery() {
    _products = const [];
    _totalElements = 0;
    return loadInitial();
  }

  Future<void> applyFilters({
    String? categoryId,
    bool clearCategory = false,
    String? subcategoryId,
    bool clearSubcategory = false,
    double? minPrice,
    bool clearMinPrice = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    List<String>? sizes,
    List<String>? colors,
    bool? inStock,
    String? sort,
  }) async {
    _debounceTimer?.cancel();
    _query = _query.copyWith(
      categoryId: categoryId,
      clearCategoryId: clearCategory,
      subcategoryId: subcategoryId,
      clearSubcategoryId: clearSubcategory,
      minPrice: minPrice,
      clearMinPrice: clearMinPrice,
      maxPrice: maxPrice,
      clearMaxPrice: clearMaxPrice,
      sizes: sizes,
      colors: colors,
      inStock: inStock,
      sort: sort,
      page: 0,
    );
    await _loadNewQuery();
  }

  Future<void> resetFilters() async {
    _debounceTimer?.cancel();
    _query = CatalogProductQuery(
      departmentId: _query.departmentId,
      categoryId: _query.categoryId,
      isNew: _query.isNew,
      isFeatured: _query.isFeatured,
    );
    await _loadNewQuery();
  }

  Future<void> retry() => loadInitial();

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _debounceTimer?.cancel();
    super.dispose();
  }
}
