import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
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

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  CachedNetworkImageProvider.defaultCacheManager = _OfflineCacheManager();
  await testMain();
}
