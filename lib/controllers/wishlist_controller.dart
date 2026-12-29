import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../core/network/api_envelope.dart';
import '../models/product.dart';
import '../models/wishlist_item.dart';
import '../repositories/wishlist_repository.dart';
import 'auth_controller.dart';

class WishlistController extends ChangeNotifier {
  // shortcut: hearts are only right for this many saved items, until the
  // backend can list just the saved product IDs.
  static const _pageSize = 100;

  final WishlistRepository _wishlistRepository;
  final AuthController _authController;
  final bool _autoLoadOnAuth;

  List<WishlistItem> _items = const [];
  Set<int> _productIds = <int>{};
  final Set<int> _pendingProductIds = <int>{};

  int _totalElements = 0;
  int _nextPage = 0;
  bool _hasNext = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasLoaded = false;
  bool _isDisposed = false;
  String? _errorMessage;
  String? _loadMoreError;
  String? _lastAuthUserId;

  WishlistController({
    required WishlistRepository wishlistRepository,
    required AuthController authController,
    bool autoLoadOnAuth = true,
  }) : _wishlistRepository = wishlistRepository,
       _authController = authController,
       _autoLoadOnAuth = autoLoadOnAuth {
    _lastAuthUserId = _authController.sessionUser?.id;
    _authController.addListener(_onAuthChanged);
  }

  List<WishlistItem> get items => List.unmodifiable(_items);
  Set<int> get productIds => Set.unmodifiable(_productIds);

  int get count {
    if (!_authController.isLoggedIn) return 0;
    return math.max(_totalElements, math.max(_items.length, _productIds.length));
  }

  int get totalElements => _totalElements;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasNext => _hasNext;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;

  /// Why the next page did not load. Scrolling does not retry it.
  String? get loadMoreError => _loadMoreError;

  bool isFavorite(int productId) =>
      _authController.isLoggedIn && _productIds.contains(productId);

  bool isProductPending(int productId) =>
      _pendingProductIds.contains(productId);

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void _onAuthChanged() {
    if (_isDisposed) return;
    if (!_authController.isLoggedIn) {
      if (_items.isNotEmpty ||
          _productIds.isNotEmpty ||
          _hasLoaded ||
          _totalElements != 0 ||
          _errorMessage != null) {
        _resetState();
        _safeNotify();
      }
      _lastAuthUserId = null;
      return;
    }

    final currentId = _authController.sessionUser?.id;
    if (currentId != _lastAuthUserId) {
      _lastAuthUserId = currentId;
      _resetState();
      _safeNotify();
      if (_autoLoadOnAuth) {
        unawaited(loadWishlist(refresh: true));
      }
    }
  }

  bool _isSessionValid(String? requestUserId) =>
      !_isDisposed &&
      _authController.isLoggedIn &&
      _authController.sessionUser?.id == requestUserId;

  void _resetState() {
    _items = const [];
    _productIds = <int>{};
    _pendingProductIds.clear();
    _totalElements = 0;
    _nextPage = 0;
    _hasNext = false;
    _isLoading = false;
    _isLoadingMore = false;
    _hasLoaded = false;
    _errorMessage = null;
    _loadMoreError = null;
  }

  Future<void> ensureLoaded() async {
    if (!_authController.isLoggedIn || _hasLoaded || _isLoading) return;
    await loadWishlist(refresh: true);
  }

  Future<void> loadWishlist({bool refresh = false}) async {
    if (!_authController.isLoggedIn) {
      _resetState();
      _safeNotify();
      return;
    }
    if (_isLoading && !refresh) return;
    if (_isLoading) return;

    final requestUserId = _authController.sessionUser?.id;
    _isLoading = true;
    _loadMoreError = null;
    _errorMessage = null;
    _safeNotify();

    try {
      final pageResp = await _wishlistRepository.getWishlist(
        page: 0,
        size: _pageSize,
      );
      if (!_isSessionValid(requestUserId)) return;
      _items = pageResp.payload;
      _productIds = _items.map((item) => item.productId).toSet();
      _totalElements = pageResp.totalElements;
      _hasNext = pageResp.hasNext;
      _nextPage = 1;
      _hasLoaded = true;
      _errorMessage = null;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return;
      _errorMessage = _formatError(e);
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadMore() async {
    if (!_authController.isLoggedIn ||
        _isLoading ||
        _isLoadingMore ||
        !_hasNext) {
      return;
    }

    final requestUserId = _authController.sessionUser?.id;
    _isLoadingMore = true;
    _loadMoreError = null;
    _safeNotify();

    try {
      final pageResp = await _wishlistRepository.getWishlist(
        page: _nextPage,
        size: _pageSize,
      );
      if (!_isSessionValid(requestUserId)) return;
      final existingIds = _items.map((e) => e.productId).toSet();
      final appended = pageResp.payload
          .where((item) => existingIds.add(item.productId))
          .toList();
      _items = [..._items, ...appended];
      _productIds = {..._productIds, ..._items.map((e) => e.productId)};
      _totalElements = pageResp.totalElements;
      _hasNext = pageResp.hasNext;
      _nextPage += 1;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return;
      _loadMoreError = _formatError(e);
    } finally {
      if (_isSessionValid(requestUserId)) {
        _isLoadingMore = false;
        _safeNotify();
      }
    }
  }

  Future<bool> toggleFavorite(Product product) async {
    if (!_authController.isLoggedIn) return false;
    if (isFavorite(product.id)) {
      return removeProduct(product.id);
    }
    return addProduct(product);
  }

  Future<bool> addProduct(Product product) async {
    if (!_authController.isLoggedIn) return false;
    if (_pendingProductIds.contains(product.id)) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prevItems = List<WishlistItem>.from(_items);
    final prevIds = Set<int>.from(_productIds);
    final prevTotal = _totalElements;

    final alreadyInIds = _productIds.contains(product.id);
    _pendingProductIds.add(product.id);
    _productIds = {..._productIds, product.id};
    if (!_items.any((item) => item.productId == product.id)) {
      _items = [WishlistItem.fromProduct(product), ..._items];
    }
    if (!alreadyInIds) {
      _totalElements += 1;
    }
    _errorMessage = null;
    _safeNotify();

    try {
      final saved = await _wishlistRepository.addToWishlist(product.id);
      if (!_isSessionValid(requestUserId)) return false;
      final index = _items.indexWhere((item) => item.productId == product.id);
      if (index != -1) {
        final updated = List<WishlistItem>.from(_items);
        updated[index] = saved;
        _items = updated;
      } else {
        _items = [saved, ..._items];
      }
      _productIds = {..._productIds, saved.productId};
      _safeNotify();
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _items = prevItems;
      _productIds = prevIds;
      _totalElements = prevTotal;
      _errorMessage = _formatError(e);
      _safeNotify();
      return false;
    } finally {
      _pendingProductIds.remove(product.id);
    }
  }

  Future<bool> removeProduct(int productId) async {
    if (!_authController.isLoggedIn) return false;
    if (_pendingProductIds.contains(productId)) return false;

    final requestUserId = _authController.sessionUser?.id;
    final prevItems = List<WishlistItem>.from(_items);
    final prevIds = Set<int>.from(_productIds);
    final prevTotal = _totalElements;

    final wasPresent = _productIds.contains(productId);
    _pendingProductIds.add(productId);
    _items = _items.where((item) => item.productId != productId).toList();
    _productIds = Set<int>.from(_productIds)..remove(productId);
    if (wasPresent && _totalElements > 0) {
      _totalElements -= 1;
    }
    _errorMessage = null;
    _safeNotify();

    try {
      await _wishlistRepository.removeFromWishlist(productId);
      if (!_isSessionValid(requestUserId)) return false;
      return true;
    } catch (e) {
      if (!_isSessionValid(requestUserId)) return false;
      _items = prevItems;
      _productIds = prevIds;
      _totalElements = prevTotal;
      _errorMessage = _formatError(e);
      _safeNotify();
      return false;
    } finally {
      _pendingProductIds.remove(productId);
    }
  }

  Future<bool> checkProductStatus(int productId) async {
    if (!_authController.isLoggedIn) return false;
    final requestUserId = _authController.sessionUser?.id;
    try {
      final res = await _wishlistRepository.checkWishlist(productId);
      if (!_isSessionValid(requestUserId)) return false;
      if (res.inWishlist) {
        if (!_productIds.contains(productId)) {
          _productIds = {..._productIds, productId};
          _safeNotify();
        }
      } else {
        final hadId = _productIds.contains(productId);
        final hadItem = _items.any((item) => item.productId == productId);
        if (hadId || hadItem) {
          _productIds = Set<int>.from(_productIds)..remove(productId);
          _items = _items.where((item) => item.productId != productId).toList();
          if (hadId && _totalElements > 0) {
            _totalElements -= 1;
          }
          _safeNotify();
        }
      }
      return res.inWishlist;
    } catch (_) {
      if (!_isSessionValid(requestUserId)) return false;
      return isFavorite(productId);
    }
  }

  String _formatError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authController.removeListener(_onAuthChanged);
    super.dispose();
  }
}
