import 'dart:convert';

import 'package:ecormmerce_ma/helpers/app_typography.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the real file for every font weight ships with the app', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    Set<int> weightsOf(String family) => {
      for (final entry in manifest)
        if (entry['family'] == family)
          for (final font in entry['fonts'] as List)
            (font['weight'] as int?) ?? 400,
    };

    expect(weightsOf(AppTypography.inter), {400, 500, 600, 700});
    expect(weightsOf(AppTypography.playfair), {700});
  });

  test('body text stays in one family when it is made bold', () {
    final bold = AppTypography.bodyMedium.copyWith(fontWeight: FontWeight.w600);
    expect(bold.fontFamily, AppTypography.inter);
    expect(AppTypography.displayMedium.fontFamily, AppTypography.playfair);
  });

  test('prices line up', () {
    expect(
      AppTypography.price().fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });
}
