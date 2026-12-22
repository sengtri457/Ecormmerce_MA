import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/recommendation_models.dart';
import '../repositories/recommendation_repository.dart';
import '../services/recent_views_store.dart';
import 'auth_controller.dart';
import 'cart_controller.dart';

class RecommendationController extends ChangeNotifier {
  final RecommendationRepository _repository;
  final RecentViewsStore _recentViewsStore;
  final AuthController _authController;
  final CartController _cartController;
  final bool _autoLoadOnAuth;

  RecommendationFeed _forYouFeed = const RecommendationFeed.empty(
    surface: RecommendationSurface.homeForYou,
  );
  RecommendationFeed _cartCrossSellFeed = const RecommendationFeed.empty(
    surface: RecommendationSurface.bagCrossSell,
  );
  final Map<int, RecommendationFeed> _similarByProductId = {};
  final Map<int, int> _similarGenerationByProduct = {};
  final Set<String> _loggedImpressions = {};

  bool _isLoadingForYou = false;
  bool _hasLoadedForYou = false;
  bool _isLoadingCartCrossSell = false;
  String? _forYouDepartmentId;
  String _lastCartSeedSignature = '';
  String? _lastAuthUserId;
  int _forYouGeneration = 0;
  int _crossSellGeneration = 0;
  bool _isDisposed = false;

  RecommendationController({
    required RecommendationRepository recommendationRepository,
    required RecentViewsStore recentViewsStore,
    required AuthController authController,
    required CartController cartController,
    bool autoLoadOnAuth = true,
  }) : _repository = recommendationRepository,
       _recentViewsStore = recentViewsStore,
       _authController = authController,
       _cartController = cartController,
       _autoLoadOnAuth = autoLoadOnAuth {
    _lastAuthUserId = _authController.sessionUser?.id;
    _lastCartSeedSignature = _buildCartSeedSignature();
    _authController.addListener(_onAuthChanged);
    _cartController.addListener(_onCartChanged);
  }

  RecommendationFeed get forYouFeed => _forYouFeed;
  RecommendationFeed get cartCrossSellFeed => _cartCrossSellFeed;
  bool get isLoadingForYou => _isLoadingForYou;
  bool get hasLoadedForYou => _hasLoadedForYou;
  bool get isLoadingCartCrossSell => _isLoadingCartCrossSell;
  List<int> get recentProductIds => _recentViewsStore.recentProductIds;

  RecommendationFeed similarFeedFor(int productId) =>
      _similarByProductId[productId] ??
      const RecommendationFeed.empty(
        surface: RecommendationSurface.productSimilar,
      );

  bool _isSessionValid(String? requestUserId) =>
      !_isDisposed && _authController.sessionUser?.id == requestUserId;

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  List<int> _collectCartProductIds() {
    final unique = <int>{};
    for (final item in _cartController.items) {
      if (item.productId > 0) unique.add(item.productId);
    }
    final sorted = unique.toList()..sort();
    return sorted;
  }

  String _buildCartSeedSignature() => _collectCartProductIds().join(',');

  void _onAuthChanged() {
    if (_isDisposed) return;
    final currentId = _authController.sessionUser?.id;
    if (currentId == _lastAuthUserId) return;

    final wasLoggedIn = _lastAuthUserId != null;
    _lastAuthUserId = currentId;
    _forYouGeneration++;
    _crossSellGeneration++;

    _forYouFeed = const RecommendationFeed.empty(
      surface: RecommendationSurface.homeForYou,
    );
    _cartCrossSellFeed = const RecommendationFeed.empty(
      surface: RecommendationSurface.bagCrossSell,
    );
    _hasLoadedForYou = false;
    _isLoadingForYou = false;
    _isLoadingCartCrossSell = false;
    _lastCartSeedSignature = '';
    _loggedImpressions.clear();

    // Strict session wipe on sign-out or User A -> User B switch.
    // On guest -> first sign-in, preserve local recent views for cold-start fallback.
    if (wasLoggedIn) {
      _recentViewsStore.clear(rotateSessionKey: true);
    }

    _safeNotify();
    if (_autoLoadOnAuth && currentId != null) {
      unawaited(loadForYou(departmentId: _forYouDepartmentId, force: true));
    }
  }

  void _onCartChanged() {
    if (_isDisposed) return;
    final sig = _buildCartSeedSignature();
    if (sig == _lastCartSeedSignature) return;
    _lastCartSeedSignature = sig;

    if (sig.isEmpty) {
      _crossSellGeneration++;
      _cartCrossSellFeed = const RecommendationFeed.empty(
        surface: RecommendationSurface.bagCrossSell,
      );
      _isLoadingCartCrossSell = false;
      _safeNotify();
      return;
    }

    if (_autoLoadOnAuth && _authController.isLoggedIn) {
      unawaited(loadCartCrossSell(force: true));
    }
  }

  Future<void> loadForYou({
    String? departmentId,
    int limit = 8,
    bool force = false,
  }) async {
    if (_isDisposed) return;
    final normalizedDept = (departmentId != null && departmentId.trim().isNotEmpty)
        ? departmentId.trim()
        : null;
    if (!force &&
        _hasLoadedForYou &&
        _forYouDepartmentId == normalizedDept) {
      return;
    }

    final generation = ++_forYouGeneration;
    final requestUserId = _authController.sessionUser?.id;
    _forYouDepartmentId = normalizedDept;
    _isLoadingForYou = true;
    _safeNotify();

    try {
      final feed = await _repository.getForYou(
        limit: limit,
        departmentId: normalizedDept,
        recentProductIds: _recentViewsStore.recentProductIds,
      );
      if (!_isSessionValid(requestUserId) || generation != _forYouGeneration) {
        return;
      }
      _forYouFeed = feed;
      _hasLoadedForYou = true;
    } catch (_) {
      // Non-blocking UX: hide recommendations silently on errors.
    } finally {
      if (_isSessionValid(requestUserId) && generation == _forYouGeneration) {
        _isLoadingForYou = false;
        _safeNotify();
      }
    }
  }

  Future<RecommendationFeed> loadSimilarProducts(
    int productId, {
    int limit = 6,
  }) async {
    if (_isDisposed || productId <= 0) {
      return const RecommendationFeed.empty(
        surface: RecommendationSurface.productSimilar,
      );
    }

    final generation = (_similarGenerationByProduct[productId] ?? 0) + 1;
    _similarGenerationByProduct[productId] = generation;

    try {
      final feed = await _repository.getSimilarProducts(
        productId,
        limit: limit,
      );
      if (_isDisposed ||
          _similarGenerationByProduct[productId] != generation) {
        return similarFeedFor(productId);
      }
      _similarByProductId[productId] = feed;
      _safeNotify();
      return feed;
    } catch (_) {
      return const RecommendationFeed.empty(
        surface: RecommendationSurface.productSimilar,
      );
    }
  }

  Future<void> loadCartCrossSell({int limit = 6, bool force = false}) async {
    if (_isDisposed) return;
    final ids = _collectCartProductIds();
    final sig = ids.join(',');
    _lastCartSeedSignature = sig;

    if (ids.isEmpty) {
      _crossSellGeneration++;
      _cartCrossSellFeed = const RecommendationFeed.empty(
        surface: RecommendationSurface.bagCrossSell,
      );
      _isLoadingCartCrossSell = false;
      _safeNotify();
      return;
    }

    final generation = ++_crossSellGeneration;
    final requestUserId = _authController.sessionUser?.id;
    _isLoadingCartCrossSell = true;
    _safeNotify();

    try {
      final feed = await _repository.getCartCrossSell(
        limit: limit,
        seedProductIds: _authController.isLoggedIn ? const [] : ids,
      );
      if (!_isSessionValid(requestUserId) ||
          generation != _crossSellGeneration) {
        return;
      }
      _cartCrossSellFeed = feed;
    } catch (_) {
      // Non-blocking UX: hide cross-sell rail silently on errors.
    } finally {
      if (_isSessionValid(requestUserId) &&
          generation == _crossSellGeneration) {
        _isLoadingCartCrossSell = false;
        _safeNotify();
      }
    }
  }

  Future<void> recordProductView(int productId) async {
    if (_isDisposed || productId <= 0) return;
    _recentViewsStore.record(productId);
    if (_authController.isLoggedIn) {
      try {
        await _repository.recordProductView(productId);
      } catch (_) {}
    }
  }

  Future<void> trackImpression({
    required RecommendationSurface surface,
    required RecommendedProductItem item,
    int? sourceProductId,
    int? position,
  }) async {
    final key = '${surface.apiValue}|${item.product.id}|${sourceProductId ?? ''}';
    if (_isDisposed || !_loggedImpressions.add(key)) return;
    await _sendEvent(
      surface: surface,
      eventType: RecommendationEventType.impression,
      productId: item.product.id,
      sourceProductId: sourceProductId,
      strategy: item.strategy,
      position: position,
    );
  }

  Future<void> trackClick({
    required RecommendationSurface surface,
    required RecommendedProductItem item,
    int? sourceProductId,
    int? position,
  }) => _sendEvent(
    surface: surface,
    eventType: RecommendationEventType.click,
    productId: item.product.id,
    sourceProductId: sourceProductId,
    strategy: item.strategy,
    position: position,
  );

  Future<void> trackAddToBag({
    required RecommendationSurface surface,
    required int productId,
    int? sourceProductId,
    RecommendationStrategy strategy = RecommendationStrategy.hybrid,
    int? position,
  }) => _sendEvent(
    surface: surface,
    eventType: RecommendationEventType.addToBag,
    productId: productId,
    sourceProductId: sourceProductId,
    strategy: strategy,
    position: position,
  );

  Future<void> _sendEvent({
    required RecommendationSurface surface,
    required RecommendationEventType eventType,
    required int productId,
    int? sourceProductId,
    required RecommendationStrategy strategy,
    int? position,
  }) async {
    if (_isDisposed || productId <= 0) return;
    final payload = RecommendationEventPayload(
      surface: surface,
      eventType: eventType,
      productId: productId,
      sourceProductId: sourceProductId,
      strategy: strategy,
      position: position,
      sessionKey: _authController.isLoggedIn
          ? null
          : _recentViewsStore.sessionKey,
    );
    try {
      await _repository.recordEvent(payload);
    } catch (_) {}
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authController.removeListener(_onAuthChanged);
    _cartController.removeListener(_onCartChanged);
    super.dispose();
  }
}
