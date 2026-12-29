import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/address_controller.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/cart_controller.dart';
import '../../controllers/catalog_controller.dart';
import '../../controllers/checkout_controller.dart';
import '../../controllers/khqr_payment_controller.dart';
import '../../controllers/order_controller.dart';
import '../../controllers/recommendation_controller.dart';
import '../../controllers/refund_controller.dart';
import '../../controllers/storefront_controller.dart';
import '../../controllers/wishlist_controller.dart';
import '../../models/order_models.dart';
import '../../repositories/address_repository.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/cart_repository.dart';
import '../../repositories/catalog_repository.dart';
import '../../repositories/checkout_repository.dart';
import '../../repositories/order_repository.dart';
import '../../repositories/payment_repository.dart';
import '../../repositories/promotion_repository.dart';
import '../../repositories/recommendation_repository.dart';
import '../../repositories/refund_repository.dart';
import '../../repositories/review_repository.dart';
import '../../repositories/storefront_repository.dart';
import '../../repositories/user_repository.dart';
import '../../repositories/wishlist_repository.dart';
import '../../services/khqr_payload_service.dart';
import '../../services/recent_searches_store.dart';
import '../../services/recent_views_store.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/idempotency.dart';

class AppDependencies {
  static AppDependencies? _instance;

  final AppConfig config;
  final ApiClient apiClient;
  final IdempotencyKeyGenerator idempotency;
  final AuthRepository authRepository;
  final UserRepository userRepository;
  final AuthController authController;
  final StorefrontRepository storefrontRepository;
  final StorefrontController storefrontController;
  final CatalogRepository catalogRepository;
  final ReviewRepository reviewRepository;
  final WishlistRepository wishlistRepository;
  final WishlistController wishlistController;
  final CartRepository cartRepository;
  final PromotionRepository promotionRepository;
  final CartController cartController;
  final AddressRepository addressRepository;
  final AddressController addressController;
  final CheckoutRepository checkoutRepository;
  final PaymentRepository paymentRepository;
  final KhqrPayloadService khqrPayloadService;
  final OrderRepository orderRepository;
  final RefundRepository refundRepository;
  final RecommendationRepository recommendationRepository;
  final RecentViewsStore recentViewsStore;
  final RecentSearchesStore recentSearchesStore;
  final RecommendationController recommendationController;

  bool get canFetchRecommendations =>
      recommendationRepository is! RemoteRecommendationRepository ||
      storefrontController.hasLoaded ||
      config.hasSupabaseConfig;

  AppDependencies({
    required this.config,
    required this.apiClient,
    required this.authRepository,
    required this.userRepository,
    required this.authController,
    required this.storefrontRepository,
    required this.storefrontController,
    required this.catalogRepository,
    required this.reviewRepository,
    required this.wishlistRepository,
    required this.wishlistController,
    required this.cartRepository,
    required this.promotionRepository,
    required this.cartController,
    required this.addressRepository,
    required this.addressController,
    required this.checkoutRepository,
    required this.paymentRepository,
    required this.orderRepository,
    required this.refundRepository,
    required this.recommendationRepository,
    required this.recentViewsStore,
    required this.recentSearchesStore,
    required this.recommendationController,
    this.khqrPayloadService = const KhqrPayloadService(),
    this.idempotency = const IdempotencyKeyGenerator(),
  });

  static AppDependencies get instance {
    return _instance ??= AppDependencies.createDefault();
  }

  static void setInstance(AppDependencies dependencies) {
    _instance = dependencies;
  }

  static void resetForTesting() {
    _instance = null;
  }

  CatalogController createCatalogController({Duration? searchDebounce}) {
    return CatalogController(
      catalogRepository,
      searchDebounce: searchDebounce ?? const Duration(milliseconds: 350),
    );
  }

  CheckoutController createCheckoutController() {
    return CheckoutController(
      checkoutRepository: checkoutRepository,
      idempotency: idempotency,
      cartController: cartController,
      initialPaymentMethods:
          storefrontController.settings.availablePaymentMethods,
    );
  }

  KhqrPaymentController createKhqrPaymentController({
    Duration? pollInterval,
    Duration? verifyCooldown,
    DateTime Function()? clock,
  }) {
    return KhqrPaymentController(
      paymentRepository: paymentRepository,
      khqrPayloadService: khqrPayloadService,
      pollInterval: pollInterval ?? KhqrPaymentController.defaultPollInterval,
      verifyCooldown:
          verifyCooldown ?? KhqrPaymentController.defaultVerifyCooldown,
      clock: clock ?? apiClient.serverNow,
    );
  }

  OrderController createOrderController({
    OrderFilter initialFilter = OrderFilter.all,
    int pageSize = 20,
  }) {
    return OrderController(
      orderRepository: orderRepository,
      initialFilter: initialFilter,
      pageSize: pageSize,
    );
  }

  RefundController createRefundController() {
    return RefundController(
      refundRepository: refundRepository,
      idempotency: idempotency,
    );
  }

  factory AppDependencies.createDefault({
    AppConfig? config,
    AuthRepository? authRepository,
    UserRepository? userRepository,
    StorefrontRepository? storefrontRepository,
    CatalogRepository? catalogRepository,
    ReviewRepository? reviewRepository,
    WishlistRepository? wishlistRepository,
    CartRepository? cartRepository,
    PromotionRepository? promotionRepository,
    AddressRepository? addressRepository,
    CheckoutRepository? checkoutRepository,
    PaymentRepository? paymentRepository,
    KhqrPayloadService? khqrPayloadService,
    OrderRepository? orderRepository,
    RefundRepository? refundRepository,
    RecommendationRepository? recommendationRepository,
    RecentViewsStore? recentViewsStore,
  }) {
    final resolved = config ?? AppConfig.fromEnvironment();
    final apiClient = ApiClient(config: resolved);

    final resolvedAuthRepo =
        authRepository ?? _resolveSupabaseAuthRepo(resolved);
    final resolvedUserRepo = userRepository ?? RemoteUserRepository(apiClient);
    final resolvedStorefrontRepo =
        storefrontRepository ?? RemoteStorefrontRepository(apiClient);
    final resolvedCatalogRepo =
        catalogRepository ?? RemoteCatalogRepository(apiClient);
    final resolvedReviewRepo =
        reviewRepository ?? RemoteReviewRepository(apiClient);
    final resolvedWishlistRepo =
        wishlistRepository ?? RemoteWishlistRepository(apiClient);
    final resolvedCartRepo = cartRepository ?? RemoteCartRepository(apiClient);
    final resolvedPromotionRepo =
        promotionRepository ?? RemotePromotionRepository(apiClient);
    final resolvedAddressRepo =
        addressRepository ?? RemoteAddressRepository(apiClient);
    final resolvedCheckoutRepo =
        checkoutRepository ?? RemoteCheckoutRepository(apiClient);
    final resolvedPaymentRepo =
        paymentRepository ?? RemotePaymentRepository(apiClient);
    final resolvedOrderRepo =
        orderRepository ?? RemoteOrderRepository(apiClient);
    final resolvedRefundRepo =
        refundRepository ?? RemoteRefundRepository(apiClient);
    final resolvedRecommendationRepo =
        recommendationRepository ?? RemoteRecommendationRepository(apiClient);
    final resolvedRecentViewsStore = recentViewsStore ?? RecentViewsStore();

    apiClient.updateAuthCallbacks(
      accessTokenProvider: () => resolvedAuthRepo.currentAccessToken,
      sessionRefresher: resolvedAuthRepo.refreshSession,
    );

    final authController = AuthController(
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
    );
    final recentSearchesStore = RecentSearchesStore();
    // The next person to sign in must not see someone else's searches.
    var lastUserId = authController.sessionUser?.id;
    authController.addListener(() {
      final userId = authController.sessionUser?.id;
      if (lastUserId != null && userId != lastUserId) {
        recentSearchesStore.clear();
      }
      lastUserId = userId;
    });
    final storefrontController = StorefrontController(resolvedStorefrontRepo);
    final wishlistController = WishlistController(
      wishlistRepository: resolvedWishlistRepo,
      authController: authController,
      autoLoadOnAuth: wishlistRepository != null || resolved.hasSupabaseConfig,
    );
    final cartController = CartController(
      cartRepository: resolvedCartRepo,
      promotionRepository: resolvedPromotionRepo,
      authController: authController,
      wishlistController: wishlistController,
      autoLoadOnAuth: cartRepository != null || resolved.hasSupabaseConfig,
    );
    final addressController = AddressController(
      addressRepository: resolvedAddressRepo,
      authController: authController,
      autoLoadOnAuth: addressRepository != null || resolved.hasSupabaseConfig,
    );
    final recommendationController = RecommendationController(
      recommendationRepository: resolvedRecommendationRepo,
      recentViewsStore: resolvedRecentViewsStore,
      authController: authController,
      cartController: cartController,
      autoLoadOnAuth:
          recommendationRepository != null || resolved.hasSupabaseConfig,
    );

    return AppDependencies(
      config: resolved,
      apiClient: apiClient,
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
      authController: authController,
      storefrontRepository: resolvedStorefrontRepo,
      storefrontController: storefrontController,
      catalogRepository: resolvedCatalogRepo,
      reviewRepository: resolvedReviewRepo,
      wishlistRepository: resolvedWishlistRepo,
      wishlistController: wishlistController,
      cartRepository: resolvedCartRepo,
      promotionRepository: resolvedPromotionRepo,
      cartController: cartController,
      addressRepository: resolvedAddressRepo,
      addressController: addressController,
      checkoutRepository: resolvedCheckoutRepo,
      paymentRepository: resolvedPaymentRepo,
      khqrPayloadService: khqrPayloadService ?? const KhqrPayloadService(),
      orderRepository: resolvedOrderRepo,
      refundRepository: resolvedRefundRepo,
      recommendationRepository: resolvedRecommendationRepo,
      recentViewsStore: resolvedRecentViewsStore,
      recentSearchesStore: recentSearchesStore,
      recommendationController: recommendationController,
    );
  }

  static AuthRepository _resolveSupabaseAuthRepo(AppConfig config) {
    if (!config.hasSupabaseConfig) {
      return NoOpAuthRepository();
    }
    try {
      return SupabaseAuthRepository(
        Supabase.instance.client,
        googleWebClientId: config.googleWebClientId,
      );
    } catch (_) {
      return NoOpAuthRepository();
    }
  }
}

class AppScope extends InheritedWidget {
  final AppDependencies dependencies;

  const AppScope({super.key, required this.dependencies, required super.child});

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    return scope?.dependencies ?? AppDependencies.instance;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      !identical(dependencies, oldWidget.dependencies);
}
