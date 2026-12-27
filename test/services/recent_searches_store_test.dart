import 'package:ecormmerce_ma/services/recent_searches_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

void main() {
  test('keeps the eight newest searches, once each', () {
    final store = RecentSearchesStore();
    for (var i = 1; i <= 9; i++) {
      store.record('term $i');
    }
    store.record('  TERM 5 ');
    store.record('   ');

    expect(store.items, hasLength(8));
    expect(store.items.first, 'TERM 5');
    expect(store.items, isNot(contains('term 1')));

    store.remove('term 5');
    expect(store.items.first, 'term 9');
    store.clear();
    expect(store.items, isEmpty);
  });

  test('signing out forgets the searches', () async {
    final harness = buildFakeAppHarness(signedIn: true);
    final deps = harness.dependencies;
    deps.recentSearchesStore.record('linen');

    await harness.authRepo.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(deps.recentSearchesStore.items, isEmpty);
  });
}
