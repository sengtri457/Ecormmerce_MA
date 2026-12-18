import 'package:flutter/foundation.dart';

class AppConfig {
  final String apiBaseUrl;
  final String supabaseUrl;
  final String supabaseAnonKey;

  const AppConfig({
    required this.apiBaseUrl,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
  });

  bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  factory AppConfig.fromEnvironment() {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return AppConfig.resolve(isAndroid: isAndroid);
  }

  factory AppConfig.resolve({
    required bool isAndroid,
    String? apiBaseUrlOverride,
    String? supabaseUrlOverride,
    String? supabaseAnonKeyOverride,
  }) {
    const envBaseUrl = String.fromEnvironment('API_BASE_URL');
    const envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const envSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

    final resolvedBaseUrl = (apiBaseUrlOverride ?? envBaseUrl).trim();
    final fallbackBaseUrl = isAndroid
        ? 'http://10.0.2.2:8080/api/v1'
        : 'http://localhost:8080/api/v1';

    return AppConfig(
      apiBaseUrl: resolvedBaseUrl.isNotEmpty
          ? resolvedBaseUrl
          : fallbackBaseUrl,
      supabaseUrl: (supabaseUrlOverride ?? envSupabaseUrl).trim(),
      supabaseAnonKey: (supabaseAnonKeyOverride ?? envSupabaseAnonKey).trim(),
    );
  }
}
