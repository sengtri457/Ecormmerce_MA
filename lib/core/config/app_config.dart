import 'package:flutter/foundation.dart';

class AppConfig {
  final String apiBaseUrl;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final bool enableDevicePreview;

  const AppConfig({
    required this.apiBaseUrl,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.enableDevicePreview = false,
  });

  bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty &&
      supabaseAnonKey.trim().isNotEmpty &&
      !_isPlaceholder(supabaseUrl) &&
      !_isPlaceholder(supabaseAnonKey);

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
    bool? enableDevicePreviewOverride,
  }) {
    const envBaseUrl = String.fromEnvironment('API_BASE_URL');
    const envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const envSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const envSupabasePublishableKey = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
    );
    const envEnableDevicePreview = String.fromEnvironment(
      'ENABLE_DEVICE_PREVIEW',
      defaultValue: 'false',
    );

    final fallbackBaseUrl = _defaultBaseUrl(isAndroid: isAndroid);
    final resolvedBaseUrl = _normalizeUrl(apiBaseUrlOverride ?? envBaseUrl);
    final resolvedSupabaseUrl = _normalizeUrl(
      supabaseUrlOverride ?? envSupabaseUrl,
    );
    final envKey = _cleanValue(envSupabaseAnonKey).isNotEmpty
        ? envSupabaseAnonKey
        : envSupabasePublishableKey;
    final resolvedSupabaseAnonKey = _cleanValue(
      supabaseAnonKeyOverride ?? envKey,
    );

    return AppConfig(
      apiBaseUrl: resolvedBaseUrl.isNotEmpty
          ? resolvedBaseUrl
          : fallbackBaseUrl,
      supabaseUrl: resolvedSupabaseUrl,
      supabaseAnonKey: resolvedSupabaseAnonKey,
      enableDevicePreview:
          enableDevicePreviewOverride ??
          _parseBool(envEnableDevicePreview, defaultValue: false),
    );
  }

  factory AppConfig.fromEnvMap(
    Map<String, String> env, {
    required bool isAndroid,
  }) {
    final fallbackBaseUrl = _defaultBaseUrl(isAndroid: isAndroid);
    final resolvedBaseUrl = _normalizeUrl(env['API_BASE_URL'] ?? '');
    final resolvedSupabaseUrl = _normalizeUrl(env['SUPABASE_URL'] ?? '');
    final rawAnonKey = _cleanValue(env['SUPABASE_ANON_KEY'] ?? '');
    final rawPublishableKey = _cleanValue(
      env['SUPABASE_PUBLISHABLE_KEY'] ?? '',
    );
    final resolvedSupabaseAnonKey = rawAnonKey.isNotEmpty
        ? rawAnonKey
        : rawPublishableKey;

    return AppConfig(
      apiBaseUrl: resolvedBaseUrl.isNotEmpty
          ? resolvedBaseUrl
          : fallbackBaseUrl,
      supabaseUrl: resolvedSupabaseUrl,
      supabaseAnonKey: resolvedSupabaseAnonKey,
      enableDevicePreview: _parseBool(
        env['ENABLE_DEVICE_PREVIEW'] ?? 'false',
        defaultValue: false,
      ),
    );
  }

  static Map<String, String> parseDotEnv(String content) {
    final result = <String, String>{};
    for (final rawLine in content.split(RegExp(r'\r?\n'))) {
      var line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) {
        continue;
      }
      if (line.startsWith('export ')) {
        line = line.substring(7).trim();
      }
      final separatorIndex = line.indexOf('=');
      if (separatorIndex <= 0) {
        continue;
      }
      final key = line.substring(0, separatorIndex).trim();
      if (key.isEmpty) {
        continue;
      }
      final rawValue = line.substring(separatorIndex + 1);
      result[key] = _cleanValue(rawValue);
    }
    return result;
  }

  static String _defaultBaseUrl({required bool isAndroid}) =>
      isAndroid
          ? 'http://10.0.2.2:8080/api/v1'
          : 'http://localhost:8080/api/v1';

  static String _cleanValue(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length >= 2) {
      final first = trimmed[0];
      final last = trimmed[trimmed.length - 1];
      if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
        return trimmed.substring(1, trimmed.length - 1).trim();
      }
    }
    return trimmed;
  }

  static String _normalizeUrl(String raw) {
    return _cleanValue(raw).replaceFirst(RegExp(r'/+$'), '');
  }

  static bool _parseBool(String raw, {required bool defaultValue}) {
    switch (_cleanValue(raw).toLowerCase()) {
      case 'true':
      case '1':
      case 'yes':
        return true;
      case 'false':
      case '0':
      case 'no':
        return false;
      default:
        return defaultValue;
    }
  }

  static bool _isPlaceholder(String value) {
    return value.contains('<') && value.contains('>');
  }
}
