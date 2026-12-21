import 'package:ecormmerce_ma/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig', () {
    test('uses platform-specific loopback default URLs', () {
      final androidConfig = AppConfig.resolve(isAndroid: true);
      final iosOrDesktopConfig = AppConfig.resolve(isAndroid: false);

      expect(androidConfig.apiBaseUrl, 'http://10.0.2.2:8080/api/v1');
      expect(iosOrDesktopConfig.apiBaseUrl, 'http://localhost:8080/api/v1');
      expect(androidConfig.hasSupabaseConfig, isFalse);
      expect(androidConfig.enableDevicePreview, isTrue);
    });

    test('honors explicit overrides and detects Supabase config', () {
      final config = AppConfig.resolve(
        isAndroid: true,
        apiBaseUrlOverride: 'https://api.example.com/api/v1',
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
        enableDevicePreviewOverride: false,
      );

      expect(config.apiBaseUrl, 'https://api.example.com/api/v1');
      expect(config.supabaseUrl, 'https://proj.supabase.co');
      expect(config.supabaseAnonKey, 'anon-key');
      expect(config.hasSupabaseConfig, isTrue);
      expect(config.enableDevicePreview, isFalse);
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
      expect(defaults.enableDevicePreview, isTrue);

      final desktopDefaults = AppConfig.fromEnvMap(const {}, isAndroid: false);
      expect(desktopDefaults.apiBaseUrl, 'http://localhost:8080/api/v1');

      final publishable = AppConfig.fromEnvMap(const {
        'API_BASE_URL': 'http://localhost:8080/api/v1/',
        'SUPABASE_URL': 'https://proj.supabase.co/',
        'SUPABASE_PUBLISHABLE_KEY': 'sb_publishable_xyz',
        'ENABLE_DEVICE_PREVIEW': 'false',
      }, isAndroid: false);

      expect(publishable.apiBaseUrl, 'http://localhost:8080/api/v1');
      expect(publishable.supabaseUrl, 'https://proj.supabase.co');
      expect(publishable.supabaseAnonKey, 'sb_publishable_xyz');
      expect(publishable.hasSupabaseConfig, isTrue);
      expect(publishable.enableDevicePreview, isFalse);
    });
  });
}
