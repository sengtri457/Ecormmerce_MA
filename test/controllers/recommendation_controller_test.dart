import 'dart:async';

import 'package:ecormmerce_ma/controllers/auth_controller.dart';
import 'package:ecormmerce_ma/controllers/cart_controller.dart';
import 'package:ecormmerce_ma/controllers/recommendation_controller.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/repositories/auth_repository.dart';
import 'package:ecormmerce_ma/repositories/cart_repository.dart';
import 'package:ecormmerce_ma/repositories/recommendation_repository.dart';
import 'package:ecormmerce_ma/repositories/user_repository.dart';
import 'package:ecormmerce_ma/services/recent_views_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

class _ControllableAuthRepo implements AuthRepository {
  AuthSessionUser? _user;
  final _ctrl = StreamController<AuthSessionUser?>.broadcast();

  void emitUser(AuthSessionUser? user) {
    _user = user;
    _ctrl.add(user);
  }

  @override
  String? get currentAccessToken => _user == null ? null : 'jwt-${_user!.id}';

  @override
  AuthSessionUser? get currentUser => _user;

  @override
  Stream<AuthSessionUser?> get authStateChanges => _ctrl.stream;

  @override
  Future<bool> refreshSession() async => _user != null;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final user = AuthSessionUser(id: 'user-a', email: email);
    emitUser(user);
    return user;
  }

  @override
  Future<AuthSignUpResult> signUp({
    required String fullName,
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> resetPasswordForEmail(String email) async {}

  @override
  Future<AuthSessionUser?> signInWithGoogle() async => null;

  @override
  Future<void> updatePassword(String password) async {}

  @override
  Future<void> signOut() async {
    emitUser(null);
  }
}

class _StubUserRepo implements UserRepository {
  @override
  Future<void> deleteCurrentUser() async {}

  @override
  Future<UserProfile> getCurrentUserProfile() async => UserProfile(
    id: 'user',
    fullName: 'User',
    email: 'user@example.com',
    avatarUrl: '',
    tier: 'Member',
    ordersCount: 0,
    wishlistCount: 0,
  );

  @override
  Future<UserProfile> updateCurrentUserProfile({
    String? fullName,
    String? phoneNumber,
    String? avatarUrl,
  }) => getCurrentUserProfile();
}

class _ControlledRecRepo implements RecommendationRepository {
  final List<(String?, List<int>, Completer<RecommendationFeed>)> forYouCalls =
      [];
  final List<(int, Completer<RecommendationFeed>)> similarCalls = [];
  final List<List<int>> crossSellSeedCalls = [];
  final List<int> recordedViews = [];
  final List<RecommendationEventPayload> recordedEvents = [];
  bool failAll = false;

  @override
  Future<RecommendationFeed> getForYou({
    int limit = 8,
    String? departmentId,
    List<int> recentProductIds = const [],
    List<int> excludeProductIds = const [],
  }) {
    if (failAll) {
      return Future.error(
        const ApiException(statusCode: 500, errorCode: 'ERR', message: 'boom'),
      );
    }
    final c = Completer<RecommendationFeed>();
    forYouCalls.add((departmentId, List<int>.from(recentProductIds), c));
    return c.future;
  }

  @override
  Future<RecommendationFeed> getSimilarProducts(
    int productId, {
    int limit = 6,
  }) {
    if (failAll) {
      return Future.error(
        const ApiException(statusCode: 500, errorCode: 'ERR', message: 'boom'),
      );
    }
    final c = Completer<RecommendationFeed>();
    similarCalls.add((productId, c));
    return c.future;
  }

  @override
  Future<RecommendationFeed> getCartCrossSell({
    int limit = 6,
    List<int> seedProductIds = const [],
  }) async {
    if (failAll) {
      throw const ApiException(
        statusCode: 500,
        errorCode: 'ERR',
        message: 'boom',
      );
    }
    crossSellSeedCalls.add(List<int>.from(seedProductIds));
    return RecommendationFeed(
      surface: RecommendationSurface.bagCrossSell,
      strategy: RecommendationStrategy.complementary,
      items: [
        RecommendedProductItem(
          product: defaultFakeProducts().last,
          reason: 'Complete your look',
          score: 70,
          strategy: RecommendationStrategy.complementary,
        ),
      ],
    );
  }

  @override
  Future<void> recordProductView(int productId) async {
    recordedViews.add(productId);
  }

  @override
  Future<void> recordEvent(RecommendationEventPayload event) async {
    recordedEvents.add(event);
  }
}

class _InMemCartRepo implements CartRepository {
  CartModel current = const CartModel.empty();

  @override
  Future<CartModel> addItem({
    required String variantId,
    required int quantity,
  }) async => current;

  @override
  Future<void> clearCart() async {
    current = const CartModel.empty();
  }

  @override
  Future<CartModel> getCurrentCart() async => current;

  @override
  Future<CartModel> moveItemToWishlist(String cartItemId) async => current;

  @override
  Future<CartModel> removeItem(String cartItemId) async => current;

  @override
  Future<CartModel> selectAll(bool selected) async => current;

  @override
  Future<CartModel> updateItem(
    String cartItemId, {
    int? quantity,
    bool? selected,
  }) async => current;
}

RecommendationFeed _feedWith(
  RecommendationSurface surface,
  List<Product> products,
) => RecommendationFeed(
  surface: surface,
  strategy: RecommendationStrategy.hybrid,
  items: products
      .map(
        (p) => RecommendedProductItem(
          product: p,
          reason: 'Picked for you',
          score: 80,
          strategy: RecommendationStrategy.hybrid,
        ),
      )
      .toList(),
);

void main() {
  late List<Product> products;

  setUp(() => products = defaultFakeProducts());

  test('guest records local views, forwards recentProductIds, and preserves them on first login', () async {
    final authRepo = _ControllableAuthRepo();
    final auth = AuthController(
      authRepository: authRepo,
      userRepository: _StubUserRepo(),
    );
    final cart = CartController(
      cartRepository: _InMemCartRepo(),
      promotionRepository: FakePromotionRepository(),
      authController: auth,
      autoLoadOnAuth: false,
    );
    final recRepo = _ControlledRecRepo();
    final store = RecentViewsStore();
    final controller = RecommendationController(
      recommendationRepository: recRepo,
      recentViewsStore: store,
      authController: auth,
      cartController: cart,
      autoLoadOnAuth: false,
    );

    // Guest view stays local (no POST /views)
    await controller.recordProductView(101);
    expect(store.recentProductIds, [101]);
    expect(recRepo.recordedViews, isEmpty);

    // Guest loadForYou forwards local recent views
    final guestLoad = controller.loadForYou();
    expect(recRepo.forYouCalls.single.$2, [101]);
    recRepo.forYouCalls.single.$3.complete(
      _feedWith(RecommendationSurface.homeForYou, [products.first]),
    );
    await guestLoad;
    expect(controller.forYouFeed.items, hasLength(1));

    // Guest -> login preserves local views for first authenticated call
    authRepo.emitUser(const AuthSessionUser(id: 'user-a', email: 'a@ex.com'));
    await pumpEventQueue();
    expect(store.recentProductIds, [101]);
    expect(controller.forYouFeed.isEmpty, isTrue);

    // Logged-in view also calls POST /views
    await controller.recordProductView(102);
    expect(recRepo.recordedViews, [102]);
    expect(store.recentProductIds, [102, 101]);

    // User A -> User B switch wipes local views and rotates sessionKey
    final keyBeforeSwitch = store.sessionKey;
    authRepo.emitUser(const AuthSessionUser(id: 'user-b', email: 'b@ex.com'));
    await pumpEventQueue();
    expect(store.recentProductIds, isEmpty);
    expect(store.sessionKey, isNot(keyBeforeSwitch));

    controller.dispose();
    cart.dispose();
    auth.dispose();
  });

  test('out-of-order loadForYou and loadSimilarProducts discard stale results', () async {
    final authRepo = _ControllableAuthRepo();
    final auth = AuthController(
      authRepository: authRepo,
      userRepository: _StubUserRepo(),
    );
    final cart = CartController(
      cartRepository: _InMemCartRepo(),
      promotionRepository: FakePromotionRepository(),
      authController: auth,
      autoLoadOnAuth: false,
    );
    final recRepo = _ControlledRecRepo();
    final controller = RecommendationController(
      recommendationRepository: recRepo,
      recentViewsStore: RecentViewsStore(),
      authController: auth,
      cartController: cart,
      autoLoadOnAuth: false,
    );

    final first = controller.loadForYou(departmentId: 'dept-1', force: true);
    final second = controller.loadForYou(departmentId: 'dept-2', force: true);

    recRepo.forYouCalls[1].$3.complete(
      _feedWith(RecommendationSurface.homeForYou, [products.last]),
    );
    await second;
    recRepo.forYouCalls[0].$3.complete(
      _feedWith(RecommendationSurface.homeForYou, [products.first]),
    );
    await first;

    expect(controller.forYouFeed.products.map((p) => p.id), [products.last.id]);

    final sim1 = controller.loadSimilarProducts(101);
    final sim2 = controller.loadSimilarProducts(101);
    recRepo.similarCalls[1].$2.complete(
      _feedWith(RecommendationSurface.productSimilar, [products.last]),
    );
    await sim2;
    recRepo.similarCalls[0].$2.complete(
      _feedWith(RecommendationSurface.productSimilar, [products.first]),
    );
    await sim1;

    expect(controller.similarFeedFor(101).products.map((p) => p.id), [
      products.last.id,
    ]);

    controller.dispose();
    cart.dispose();
    auth.dispose();
  });

  test('errors fail silently, impressions deduplicate, and dispose is safe', () async {
    final authRepo = _ControllableAuthRepo();
    final auth = AuthController(
      authRepository: authRepo,
      userRepository: _StubUserRepo(),
    );
    final cart = CartController(
      cartRepository: _InMemCartRepo(),
      promotionRepository: FakePromotionRepository(),
      authController: auth,
      autoLoadOnAuth: false,
    );
    final recRepo = _ControlledRecRepo()..failAll = true;
    final store = RecentViewsStore();
    final controller = RecommendationController(
      recommendationRepository: recRepo,
      recentViewsStore: store,
      authController: auth,
      cartController: cart,
      autoLoadOnAuth: false,
    );

    await controller.loadForYou(force: true);
    expect(controller.forYouFeed.isEmpty, isTrue);
    final sim = await controller.loadSimilarProducts(101);
    expect(sim.isEmpty, isTrue);

    recRepo.failAll = false;
    final item = RecommendedProductItem(
      product: products.first,
      reason: 'Trending now',
      score: 50,
      strategy: RecommendationStrategy.trendingFallback,
    );
    await controller.trackImpression(
      surface: RecommendationSurface.homeForYou,
      item: item,
      position: 0,
    );
    await controller.trackImpression(
      surface: RecommendationSurface.homeForYou,
      item: item,
      position: 0,
    );
    expect(recRepo.recordedEvents, hasLength(1));
    expect(recRepo.recordedEvents.single.sessionKey, store.sessionKey);

    // Late response after dispose does not throw
    unawaited(controller.loadForYou(force: true));
    controller.dispose();
    recRepo.forYouCalls.single.$3.complete(
      _feedWith(RecommendationSurface.homeForYou, products),
    );
    await pumpEventQueue();

    cart.dispose();
    auth.dispose();
  });

  test('cart cross-sell ignores quantity edits and refreshes only when product IDs change', () async {
    final authRepo = _ControllableAuthRepo();
    final auth = AuthController(
      authRepository: authRepo,
      userRepository: _StubUserRepo(),
    );
    final cartRepo = _InMemCartRepo();
    final cart = CartController(
      cartRepository: cartRepo,
      promotionRepository: FakePromotionRepository(),
      authController: auth,
      autoLoadOnAuth: false,
    );
    final recRepo = _ControlledRecRepo();
    final controller = RecommendationController(
      recommendationRepository: recRepo,
      recentViewsStore: RecentViewsStore(),
      authController: auth,
      cartController: cart,
      autoLoadOnAuth: true,
    );

    authRepo.emitUser(const AuthSessionUser(id: 'user-a', email: 'a@ex.com'));
    await pumpEventQueue();

    cartRepo.current = CartModel(
      items: [
        CartItem(
          id: 'ci-1',
          productId: 101,
          variantId: 'var-101-m',
          title: 'Blazer',
          brand: 'MA',
          price: 120,
          originalPrice: 120,
          color: 'Black',
          size: 'M',
          quantity: 1,
          imageUrl: '',
        ),
      ],
      totalLineItems: 1,
      totalQuantity: 1,
      selectedQuantity: 1,
      estimatedSubtotal: 120,
      estimatedShippingFee: 0,
      freeShippingThreshold: 100,
      estimatedTotal: 120,
    );
    await cart.loadCart(refresh: true);
    await pumpEventQueue();
    expect(recRepo.crossSellSeedCalls, hasLength(1));
    // Logged-in uses empty seedProductIds so backend reads authoritative bag
    expect(recRepo.crossSellSeedCalls.single, isEmpty);

    // Quantity edit on same productId must NOT trigger another cross-sell call
    await cart.updateItemQuantity('ci-1', 2);
    await pumpEventQueue();
    expect(recRepo.crossSellSeedCalls, hasLength(1));

    // Emptying bag clears cross-sell feed without another call
    await cart.clearCart();
    await pumpEventQueue();
    expect(controller.cartCrossSellFeed.isEmpty, isTrue);
    expect(recRepo.crossSellSeedCalls, hasLength(1));

    controller.dispose();
    cart.dispose();
    auth.dispose();
  });
}
