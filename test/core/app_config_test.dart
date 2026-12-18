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
    });

    test('honors explicit overrides and detects Supabase config', () {
      final config = AppConfig.resolve(
        isAndroid: true,
        apiBaseUrlOverride: 'https://api.example.com/api/v1',
        supabaseUrlOverride: 'https://proj.supabase.co',
        supabaseAnonKeyOverride: 'anon-key',
      );

      expect(config.apiBaseUrl, 'https://api.example.com/api/v1');
      expect(config.hasSupabaseConfig, isTrue);
    });
  });
}
