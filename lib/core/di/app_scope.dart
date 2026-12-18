import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/storefront_controller.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/storefront_repository.dart';
import '../../repositories/user_repository.dart';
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

  AppDependencies({
    required this.config,
    required this.apiClient,
    required this.authRepository,
    required this.userRepository,
    required this.authController,
    required this.storefrontRepository,
    required this.storefrontController,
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

  factory AppDependencies.createDefault({
    AppConfig? config,
    AuthRepository? authRepository,
    UserRepository? userRepository,
    StorefrontRepository? storefrontRepository,
  }) {
    final resolved = config ?? AppConfig.fromEnvironment();
    final apiClient = ApiClient(config: resolved);

    final resolvedAuthRepo = authRepository ?? _resolveSupabaseAuthRepo(resolved);
    final resolvedUserRepo = userRepository ?? RemoteUserRepository(apiClient);
    final resolvedStorefrontRepo =
        storefrontRepository ?? RemoteStorefrontRepository(apiClient);

    apiClient.updateAuthCallbacks(
      accessTokenProvider: () => resolvedAuthRepo.currentAccessToken,
      sessionRefresher: resolvedAuthRepo.refreshSession,
    );

    final authController = AuthController(
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
    );
    final storefrontController = StorefrontController(resolvedStorefrontRepo);

    return AppDependencies(
      config: resolved,
      apiClient: apiClient,
      authRepository: resolvedAuthRepo,
      userRepository: resolvedUserRepo,
      authController: authController,
      storefrontRepository: resolvedStorefrontRepo,
      storefrontController: storefrontController,
    );
  }

  static AuthRepository _resolveSupabaseAuthRepo(AppConfig config) {
    if (!config.hasSupabaseConfig) {
      return NoOpAuthRepository();
    }
    try {
      return SupabaseAuthRepository(Supabase.instance.client);
    } catch (_) {
      return NoOpAuthRepository();
    }
  }
}

class AppScope extends InheritedWidget {
  final AppDependencies dependencies;

  const AppScope({
    super.key,
    required this.dependencies,
    required super.child,
  });

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    return scope?.dependencies ?? AppDependencies.instance;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      !identical(dependencies, oldWidget.dependencies);
}
