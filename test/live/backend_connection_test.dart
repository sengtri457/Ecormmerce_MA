import 'dart:io';

import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:ecormmerce_ma/core/network/api_client.dart';
import 'package:ecormmerce_ma/models/recommendation_models.dart';
import 'package:ecormmerce_ma/repositories/catalog_repository.dart';
import 'package:ecormmerce_ma/repositories/recommendation_repository.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const bool _runLive = bool.fromEnvironment(
  'RUN_LIVE_BACKEND_TEST',
  defaultValue: false,
);

AppConfig _resolveLiveConfig() {
  const defineBaseUrl = String.fromEnvironment('API_BASE_URL');
  const defineSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
  const defineAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  const definePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  final hasDefineBaseUrl = defineBaseUrl.trim().isNotEmpty;
  final envFile = File('.env');
  if (!hasDefineBaseUrl && envFile.existsSync()) {
    final envMap = AppConfig.parseDotEnv(envFile.readAsStringSync());
    if (defineSupabaseUrl.trim().isNotEmpty) {
      envMap['SUPABASE_URL'] = defineSupabaseUrl;
    }
    if (defineAnonKey.trim().isNotEmpty) {
      envMap['SUPABASE_ANON_KEY'] = defineAnonKey;
    }
    if (definePublishableKey.trim().isNotEmpty) {
      envMap['SUPABASE_PUBLISHABLE_KEY'] = definePublishableKey;
    }
    return AppConfig.fromEnvMap(envMap, isAndroid: Platform.isAndroid);
  }

  return AppConfig.fromEnvironment();
}

void main() {
  late AppConfig config;
  late ApiClient apiClient;
  late RemoteStorefrontRepository storefrontRepo;
  late RemoteCatalogRepository catalogRepo;
  late RemoteRecommendationRepository recommendationRepo;

  setUpAll(() {
    if (!_runLive) return;
    HttpOverrides.global = null;
    config = _resolveLiveConfig();
    apiClient = ApiClient(config: config);
    storefrontRepo = RemoteStorefrontRepository(apiClient);
    catalogRepo = RemoteCatalogRepository(apiClient);
    recommendationRepo = RemoteRecommendationRepository(apiClient);
  });

  const skipReason =
      'Opt-in live backend test. Run with --dart-define-from-file=.env --dart-define=RUN_LIVE_BACKEND_TEST=true';

  group(
    'Live backend connection',
    () {
      test(
        'connects to GET /storefront/settings and parses PublicStoreSettings',
        () async {
          final settings = await storefrontRepo.getSettings();
          expect(settings.storeName, isNotNull);
        },
        skip: _runLive ? false : skipReason,
      );

      test(
        'connects to GET /storefront/banners and parses StoreBanner list',
        () async {
          final banners = await storefrontRepo.getBanners();
          expect(banners, isA<List<dynamic>>());
        },
        skip: _runLive ? false : skipReason,
      );

      test(
        'connects to GET /catalog/departments and parses DepartmentTaxonomy list',
        () async {
          final departments = await storefrontRepo.getDepartments();
          expect(departments, isA<List<dynamic>>());
        },
        skip: _runLive ? false : skipReason,
      );

      test(
        'connects to GET /catalog/products and parses PaginationResponse<Product>',
        () async {
          final page = await catalogRepo.getProducts(
            const CatalogProductQuery(page: 0, size: 5),
          );
          expect(page.payload, isA<List<dynamic>>());
        },
        skip: _runLive ? false : skipReason,
      );

      test(
        'connects to GET /catalog/products/homepage and parses HomePageProducts',
        () async {
          final homepage = await storefrontRepo.getHomePageProducts(size: 4);
          expect(homepage.exclusiveProducts, isA<List<dynamic>>());
          expect(homepage.bestSellingProducts, isA<List<dynamic>>());
        },
        skip: _runLive ? false : skipReason,
      );

      test(
        'connects to GET /recommendations/for-you and parses RecommendationFeed',
        () async {
          final feed = await recommendationRepo.getForYou(limit: 4);
          expect(feed.surface, RecommendationSurface.homeForYou);
        },
        skip: _runLive ? false : skipReason,
      );
    },
  );
}
