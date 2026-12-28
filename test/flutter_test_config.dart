import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:ecormmerce_ma/helpers/app_typography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fails every download at once. A real one never ends in a widget test, so
/// its pulsing placeholder would keep pumpAndSettle waiting.
class _OfflineCacheManager extends Fake implements BaseCacheManager {
  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) => Stream.error(Exception('No network in tests: $url'));
}

/// Tests do not load the fonts in pubspec.yaml, and the wide placeholder font
/// would report overflows no shopper sees. The files are read directly, because
/// starting the test binding here would block real HTTP.
Future<void> _loadFonts() async {
  for (final family in [AppTypography.inter, AppTypography.playfair]) {
    final loader = FontLoader(family);
    for (final file in Directory('assets/google_fonts').listSync()) {
      final name = file.uri.pathSegments.last;
      if (file is File && name.startsWith(family) && name.endsWith('.ttf')) {
        loader.addFont(file.readAsBytes().then(ByteData.sublistView));
      }
    }
    await loader.load();
  }
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  CachedNetworkImageProvider.defaultCacheManager = _OfflineCacheManager();
  await _loadFonts();
  await testMain();
}
