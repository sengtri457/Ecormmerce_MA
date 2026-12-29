import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig', () {
    test('uses platform-specific loopback default URLs', () {
      final androidConfig = AppConfig.resolve(isAndroid: true);
      final iosOrDesktopConfig = AppConfig.resolve(isAndroid: false);

      expect(androidConfig.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
      expect(iosOrDesktopConfig.apiBaseUrl, 'http://localhost:8080/api/v1');
      expect(androidConfig.hasSupabaseConfig, isFalse);
      expect(androidConfig.enableDevicePreview, isFalse);
    });

    test('honors explicit overrides and detects Supabase config', () {
      final config = AppConfig.resolve(
        isAndroid: true,
        apiBaseUrlOverride: 'https://api.example.com/api/v1',
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
        enableDevicePreviewOverride: true,
      );

      expect(config.apiBaseUrl, 'https://api.example.com/api/v1');
      expect(config.supabaseUrl, 'https://proj.supabase.co');
      expect(config.supabaseAnonKey, 'anon-key');
      expect(config.hasSupabaseConfig, isTrue);
      expect(config.enableDevicePreview, isTrue);
    });

    test('normalizes trailing slashes and strips surrounding quotes', () {
      final config = AppConfig.resolve(
        isAndroid: false,
        apiBaseUrlOverride: '  "http://localhost:8080/api/v1///"  ',
        supabaseUrlOverride: " 'https://proj.supabase.co/' ",
        supabaseAnonKeyOverride: ' "sb_publishable_abc123" ',
      );

      expect(config.apiBaseUrl, 'http://localhost:8080/api/v1');
      expect(config.supabaseUrl, 'https://proj.supabase.co');
      expect(config.supabaseAnonKey, 'sb_publishable_abc123');
      expect(config.hasSupabaseConfig, isTrue);
    });

    test('treats angle-bracket placeholders as unconfigured Supabase', () {
      final config = AppConfig.resolve(
        isAndroid: false,
        supabaseUrlOverride: 'https://<your-project>.supabase.co',
        supabaseAnonKeyOverride: '<your-anon-key>',
      );

      expect(config.hasSupabaseConfig, isFalse);
    });

    test('parseDotEnv handles comments, export, quotes, and = in values', () {
      const content = '''
# Comment line
   
API_BASE_URL="http://192.168.1.50:8080/api/v1/"
export SUPABASE_URL='https://demo.supabase.co/'
SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiJ9.abc=def==
EMPTY_KEY=
ENABLE_DEVICE_PREVIEW=false
INVALID_LINE_WITHOUT_EQUALS
''';

      final parsed = AppConfig.parseDotEnv(content);

      expect(parsed['API_BASE_URL'], 'http://192.168.1.50:8080/api/v1/');
      expect(parsed['SUPABASE_URL'], 'https://demo.supabase.co/');
      expect(parsed['SUPABASE_ANON_KEY'], 'eyJhbGciOiJIUzI1NiJ9.abc=def==');
      expect(parsed['EMPTY_KEY'], '');
      expect(parsed['ENABLE_DEVICE_PREVIEW'], 'false');
      expect(parsed.containsKey('INVALID_LINE_WITHOUT_EQUALS'), isFalse);
    });

    test('fromEnvMap applies defaults, publishable key alias, and flags', () {
      final defaults = AppConfig.fromEnvMap(const {}, isAndroid: true);
      expect(defaults.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
      expect(defaults.hasSupabaseConfig, isFalse);
      expect(defaults.enableDevicePreview, isFalse);

      final desktopDefaults = AppConfig.fromEnvMap(const {}, isAndroid: false);
      expect(desktopDefaults.apiBaseUrl, 'http://localhost:8080/api/v1');

      final publishable = AppConfig.fromEnvMap(const {
        'API_BASE_URL': 'http://localhost:8080/api/v1/',
        'SUPABASE_URL': 'https://proj.supabase.co/',
        'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_xyz',
        'ENABLE_DEVICE_PREVIEW': 'true',
      }, isAndroid: false);

      expect(publishable.apiBaseUrl, 'http://localhost:8080/api/v1');
      expect(publishable.supabaseUrl, 'https://proj.supabase.co');
      expect(publishable.supabaseAnonKey, 'sb_publishable_xyz');
      expect(publishable.hasSupabaseConfig, isTrue);
      expect(publishable.enableDevicePreview, isTrue);
    });

    test('rewrites loopback API_BASE_URL hosts to 10.0.2.2 on Android', () {
      const cases = <String, String>{
        'http://localhost:8080/api/v1': 'http://10.0.2.2:8080/api/v1',
        '  "http://LOCALHOST:9090/api/v1///"  ': 'http://10.0.2.2:9090/api/v1',
        'http://127.0.0.1:8080/api/v1': 'http://10.0.2.2:8080/api/v1',
        'http://[::1]:8080/api/v1': 'http://10.0.2.2:8080/api/v1',
        'https://localhost:8443/api/v1': 'https://10.0.2.2:8443/api/v1',
      };

      for (final entry in cases.entries) {
        final resolved = AppConfig.resolve(
          isAndroid: true,
          apiBaseUrlOverride: entry.key,
        );
        expect(resolved.apiBaseUrl, entry.value, reason: 'resolve(${entry.key})');

        final fromEnv = AppConfig.fromEnvMap(
          {'API_BASE_URL': entry.key},
          isAndroid: true,
        );
        expect(
          fromEnv.apiBaseUrl,
          entry.value,
          reason: 'fromEnvMap(${entry.key})',
        );
      }
    });

    test('preserves non-loopback hosts on Android and loopback on non-Android', () {
      const androidUnchanged = [
        'http://192.168.1.50:8080/api/v1',
        'http://10.0.2.2:8080/api/v1',
        'https://localhost.example.com/api/v1',
      ];
      for (final url in androidUnchanged) {
        final config = AppConfig.resolve(
          isAndroid: true,
          apiBaseUrlOverride: url,
        );
        expect(config.apiBaseUrl, url);
      }

      const nonAndroidUnchanged = [
        'http://localhost:8080/api/v1',
        'http://127.0.0.1:8080/api/v1',
      ];
      for (final url in nonAndroidUnchanged) {
        final config = AppConfig.resolve(
          isAndroid: false,
          apiBaseUrlOverride: url,
        );
        expect(config.apiBaseUrl, url);
      }
    });

    test('supports opting out of Android localhost rewrite', () {
      final resolved = AppConfig.resolve(
        isAndroid: true,
        apiBaseUrlOverride: 'http://localhost:8080/api/v1',
        rewriteAndroidLocalhostOverride: false,
      );
      expect(resolved.apiBaseUrl, 'http://localhost:8080/api/v1');

      final fromEnv = AppConfig.fromEnvMap(const {
        'API_BASE_URL': 'http://localhost:8080/api/v1',
        'REWRITE_ANDROID_LOCALHOST': 'false',
      }, isAndroid: true);
      expect(fromEnv.apiBaseUrl, 'http://localhost:8080/api/v1');
    });

    test('preserves localhost on physical Android devices and rewrites on emulators', () {
      final physicalDefault = AppConfig.resolve(
        isAndroid: true,
        isAndroidEmulator: false,
      );
      expect(physicalDefault.apiBaseUrl, 'http://localhost:8080/api/v1');

      final physicalOverride = AppConfig.resolve(
        isAndroid: true,
        isAndroidEmulator: false,
        apiBaseUrlOverride: 'http://localhost:8080/api/v1',
      );
      expect(physicalOverride.apiBaseUrl, 'http://localhost:8080/api/v1');

      final physicalFromEnv = AppConfig.fromEnvMap(
        const {'API_BASE_URL': 'http://localhost:8080/api/v1'},
        isAndroid: true,
        isAndroidEmulator: false,
      );
      expect(physicalFromEnv.apiBaseUrl, 'http://localhost:8080/api/v1');

      final emulatorOverride = AppConfig.resolve(
        isAndroid: true,
        isAndroidEmulator: true,
        apiBaseUrlOverride: 'http://localhost:8080/api/v1',
      );
      expect(emulatorOverride.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
    });

    test('parses GOOGLE_WEB_CLIENT_ID from resolve and fromEnvMap', () {
      final resolved = AppConfig.resolve(
        isAndroid: true,
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
        googleWebClientIdOverride:
            '  "12345-web.apps.googleusercontent.com"  ',
      );
      expect(
        resolved.googleWebClientId,
        '12345-web.apps.googleusercontent.com',
      );
      expect(resolved.hasGoogleWebClientId, isTrue);

      final fromEnv = AppConfig.fromEnvMap(const {
        'SUPABASE_URL': 'https://proj.supabase.co',
        'SUPABASE_ANON_KEY': 'anon-key',
        'GOOGLE_WEB_CLIENT_ID': '98765-web.apps.googleusercontent.com',
      }, isAndroid: true);
      expect(fromEnv.googleWebClientId, '98765-web.apps.googleusercontent.com');
      expect(fromEnv.hasGoogleWebClientId, isTrue);
    });

    test('isGoogleSignInEnabledFor enforces platform and config requirements', () {
      final noSupabase = AppConfig.resolve(
        isAndroid: true,
        googleWebClientIdOverride: '12345-web.apps.googleusercontent.com',
      );
      expect(
        noSupabase.isGoogleSignInEnabledFor(
          isWeb: true,
          platform: TargetPlatform.android,
        ),
        isFalse,
      );
      expect(
        noSupabase.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        isFalse,
      );

      final webOnly = AppConfig.resolve(
        isAndroid: false,
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
      );
      expect(
        webOnly.isGoogleSignInEnabledFor(
          isWeb: true,
          platform: TargetPlatform.macOS,
        ),
        isTrue,
      );
      expect(
        webOnly.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        isFalse,
      );

      final placeholderClientId = AppConfig.resolve(
        isAndroid: true,
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
        googleWebClientIdOverride: '<your-web-client-id>',
      );
      expect(placeholderClientId.hasGoogleWebClientId, isFalse);
      expect(
        placeholderClientId.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        isFalse,
      );

      final fullConfig = AppConfig.resolve(
        isAndroid: true,
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
        googleWebClientIdOverride: '12345-web.apps.googleusercontent.com',
      );
      expect(
        fullConfig.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.android,
        ),
        isTrue,
      );
      expect(
        fullConfig.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.iOS,
        ),
        isFalse,
      );
      expect(
        fullConfig.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.windows,
        ),
        isFalse,
      );
      expect(
        fullConfig.isGoogleSignInEnabledFor(
          isWeb: false,
          platform: TargetPlatform.macOS,
        ),
        isFalse,
      );
    });
  });
}
