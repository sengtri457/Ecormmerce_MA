import 'dart:convert';

import 'package:ecormmerce_ma/helpers/app_typography.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final styles = <String, TextStyle>{
    'displayLarge': AppTypography.displayLarge,
    'displayMedium': AppTypography.displayMedium,
    'displaySmall': AppTypography.displaySmall,
    'headingMedium': AppTypography.headingMedium,
    'headingSmall': AppTypography.headingSmall,
    'bodyLarge': AppTypography.bodyLarge,
    'bodyMedium': AppTypography.bodyMedium,
    'bodySmall': AppTypography.bodySmall,
    'price': AppTypography.price(),
    'formLabel': AppTypography.formLabel,
    'button': AppTypography.button,
    'badge': AppTypography.badge,
  };

  test('one font family ships, with a real file for every weight', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final entries = manifest.where(
      (entry) => entry['family'] == AppTypography.fontFamily,
    );
    final weights = {
      for (final entry in entries)
        for (final font in entry['fonts'] as List)
          (font['weight'] as int?) ?? 400,
    };
    expect(weights, {400, 500, 600});
    expect(
      manifest.map((entry) => entry['family']),
      isNot(anyOf(contains('Inter'), contains('PlayfairDisplay'))),
    );
  });

  test('every style uses a shipped weight and a size on the scale', () {
    for (final MapEntry(key: name, value: style) in styles.entries) {
      expect(style.fontFamily, AppTypography.fontFamily, reason: name);
      expect(
        const [FontWeight.w400, FontWeight.w500, FontWeight.w600],
        contains(style.fontWeight),
        reason: name,
      );
      expect(
        const [28.0, 22.0, 18.0, 16.0, 14.0, 12.0, 11.0],
        contains(style.fontSize),
        reason: name,
      );
    }
  });

  test('prices line up', () {
    expect(
      AppTypography.price().fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });
}
