import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppConfig {
  static const MethodChannel _deviceChannel = MethodChannel(
    'com.example.ecormmerce_ma/device',
  );

  final String apiBaseUrl;
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String googleWebClientId;
  final bool enableDevicePreview;

  const AppConfig({
    required this.apiBaseUrl,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    this.googleWebClientId = '',
    this.enableDevicePreview = false,
  });

  bool get hasSupabaseConfig =>
      supabaseUrl.trim().isNotEmpty &&
      supabaseAnonKey.trim().isNotEmpty &&
      !_isPlaceholder(supabaseUrl) &&
      !_isPlaceholder(supabaseAnonKey);

  bool get hasGoogleWebClientId =>
      googleWebClientId.trim().isNotEmpty &&
      !_isPlaceholder(googleWebClientId);

  bool get hasGoogleSignInConfig => isGoogleSignInEnabledFor(
    isWeb: kIsWeb,
    platform: defaultTargetPlatform,
  );

  bool isGoogleSignInEnabledFor({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (!hasSupabaseConfig) return false;
    if (isWeb) return true;
    return platform == TargetPlatform.android && hasGoogleWebClientId;
  }

  factory AppConfig.fromEnvironment() {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return AppConfig.resolve(isAndroid: isAndroid);
  }

  static Future<AppConfig> fromEnvironmentAsync() async {
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    bool? isAndroidEmulator;
    if (isAndroid) {
      try {
        isAndroidEmulator =
            await _deviceChannel.invokeMethod<bool>('isAndroidEmulator') ??
            false;
      } on PlatformException {
        isAndroidEmulator = false;
      } on MissingPluginException {
        isAndroidEmulator = false;
      }
    }
    return AppConfig.resolve(
      isAndroid: isAndroid,
      isAndroidEmulator: isAndroidEmulator,
    );
  }

  factory AppConfig.resolve({
    required bool isAndroid,
    bool? isAndroidEmulator,
    String? apiBaseUrlOverride,
    String? supabaseUrlOverride,
    String? supabaseAnonKeyOverride,
    String? googleWebClientIdOverride,
    bool? enableDevicePreviewOverride,
    bool? rewriteAndroidLocalhostOverride,
  }) {
    const envBaseUrl = String.fromEnvironment('API_BASE_URL');
    const envSupabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const envSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const envSupabasePublishableKey = String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
    );
    const envGoogleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
    const envEnableDevicePreview = String.fromEnvironment(
      'ENABLE_DEVICE_PREVIEW',
      defaultValue: 'false',
    );
    const envRewriteAndroidLocalhost = String.fromEnvironment(
      'REWRITE_ANDROID_LOCALHOST',
      defaultValue: 'true',
    );

    final useEmulatorLoopback = isAndroid && (isAndroidEmulator ?? true);
    final rewriteAndroidLocalhost =
        rewriteAndroidLocalhostOverride ??
        _parseBool(envRewriteAndroidLocalhost, defaultValue: true);
    final resolvedBaseUrl = _resolveApiBaseUrl(
      apiBaseUrlOverride ?? envBaseUrl,
      useEmulatorLoopback: useEmulatorLoopback,
      rewriteAndroidLocalhost: rewriteAndroidLocalhost,
    );
    final resolvedSupabaseUrl = _normalizeUrl(
      supabaseUrlOverride ?? envSupabaseUrl,
    );
    final envKey = _cleanValue(envSupabaseAnonKey).isNotEmpty
        ? envSupabaseAnonKey
        : envSupabasePublishableKey;
    final resolvedSupabaseAnonKey = _cleanValue(
      supabaseAnonKeyOverride ?? envKey,
    );
    final resolvedGoogleWebClientId = _cleanValue(
      googleWebClientIdOverride ?? envGoogleWebClientId,
    );

    return AppConfig(
      apiBaseUrl: resolvedBaseUrl,
      supabaseUrl: resolvedSupabaseUrl,
      supabaseAnonKey: resolvedSupabaseAnonKey,
      googleWebClientId: resolvedGoogleWebClientId,
      enableDevicePreview:
          enableDevicePreviewOverride ??
          _parseBool(envEnableDevicePreview, defaultValue: false),
    );
  }

  factory AppConfig.fromEnvMap(
    Map<String, String> env, {
    required bool isAndroid,
    bool? isAndroidEmulator,
  }) {
    final useEmulatorLoopback = isAndroid && (isAndroidEmulator ?? true);
    final rewriteAndroidLocalhost = _parseBool(
      env['REWRITE_ANDROID_LOCALHOST'] ?? 'true',
      defaultValue: true,
    );
    final resolvedBaseUrl = _resolveApiBaseUrl(
      env['API_BASE_URL'] ?? '',
      useEmulatorLoopback: useEmulatorLoopback,
      rewriteAndroidLocalhost: rewriteAndroidLocalhost,
    );
    final resolvedSupabaseUrl = _normalizeUrl(env['SUPABASE_URL'] ?? '');
    final rawAnonKey = _cleanValue(env['SUPABASE_ANON_KEY'] ?? '');
    final rawPublishableKey = _cleanValue(
      env['SUPABASE_PUBLISHABLE_KEY'] ?? '',
    );
    final resolvedSupabaseAnonKey = rawAnonKey.isNotEmpty
        ? rawAnonKey
        : rawPublishableKey;

    return AppConfig(
      apiBaseUrl: resolvedBaseUrl,
      supabaseUrl: resolvedSupabaseUrl,
      supabaseAnonKey: resolvedSupabaseAnonKey,
      googleWebClientId: _cleanValue(env['GOOGLE_WEB_CLIENT_ID'] ?? ''),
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

  static String _defaultBaseUrl({required bool useEmulatorLoopback}) =>
      useEmulatorLoopback
          ? 'http://10.0.2.2:8080/api/v1'
          : 'http://localhost:8080/api/v1';

  static String _resolveApiBaseUrl(
    String rawUrl, {
    required bool useEmulatorLoopback,
    required bool rewriteAndroidLocalhost,
  }) {
    final normalized = _normalizeUrl(rawUrl);
    if (normalized.isEmpty) {
      return _defaultBaseUrl(useEmulatorLoopback: useEmulatorLoopback);
    }
    if (useEmulatorLoopback && rewriteAndroidLocalhost) {
      return _rewriteLoopbackForAndroid(normalized);
    }
    return normalized;
  }

  static String _rewriteLoopbackForAndroid(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return url;
    }
    final host = uri.host.toLowerCase();
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1') {
      return _normalizeUrl(uri.replace(host: '10.0.2.2').toString());
    }
    return url;
  }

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
