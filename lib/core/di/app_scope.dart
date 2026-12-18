import 'package:flutter/widgets.dart';
import '../config/app_config.dart';
import '../network/api_client.dart';
import '../network/idempotency.dart';

class AppDependencies {
  static AppDependencies? _instance;

  final AppConfig config;
  final ApiClient apiClient;
  final IdempotencyKeyGenerator idempotency;

  AppDependencies({
    required this.config,
    required this.apiClient,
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

  factory AppDependencies.createDefault({AppConfig? config}) {
    final resolved = config ?? AppConfig.fromEnvironment();
    return AppDependencies(
      config: resolved,
      apiClient: ApiClient(config: resolved),
    );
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
