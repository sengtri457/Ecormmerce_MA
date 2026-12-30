import 'dart:math';

import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.1 contrast ratio. A see-through [background] is seen over white.
double _contrast(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = Color.alphaBlend(background, AppColors.white).computeLuminance();
  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

final _isReadable = greaterThanOrEqualTo(4.5);

void main() {
  const textColors = {
    'textPrimary': AppColors.textPrimary,
    'textSecondary': AppColors.textSecondary,
    'textMuted': AppColors.textMuted,
    'placeholder': AppColors.placeholder,
    'terracotta': AppColors.terracotta,
    'alertRed': AppColors.alertRed,
    'saleRed': AppColors.saleRed,
    'success': AppColors.success,
  };
  const surfaces = {
    'white': AppColors.white,
    'background': AppColors.background,
    'surfaceLight': AppColors.surfaceLight,
    'surfaceSubtle': AppColors.surfaceSubtle,
    'tagBg': AppColors.tagBg,
  };

  test('text colors are readable on every surface', () {
    for (final text in textColors.entries) {
      for (final surface in surfaces.entries) {
        expect(
          _contrast(text.value, surface.value),
          _isReadable,
          reason: '${text.key} on ${surface.key}',
        );
      }
    }
  });

  test('status colors are readable on their own tint and under white', () {
    for (final name in ['terracotta', 'alertRed', 'success']) {
      final color = textColors[name]!;
      expect(
        _contrast(color, color.withValues(alpha: 0.10)),
        _isReadable,
        reason: '$name on its tint',
      );
      expect(
        _contrast(AppColors.white, color),
        _isReadable,
        reason: 'white on $name',
      );
    }
  });

  test('frosted glass stays readable over black and white', () {
    final overDark = Color.alphaBlend(
      AppColors.background.withValues(alpha: 0.82),
      const Color(0xFF000000),
    );
    final overLight = Color.alphaBlend(
      AppColors.background.withValues(alpha: 0.82),
      AppColors.white,
    );
    for (final bg in [overDark, overLight]) {
      expect(_contrast(AppColors.textPrimary, bg), _isReadable);
      expect(_contrast(AppColors.textSecondary, bg), _isReadable);
      expect(_contrast(AppColors.textMuted, bg), _isReadable);
      expect(_contrast(AppColors.terracotta, bg), _isReadable);
    }
    expect(_contrast(AppColors.white, AppColors.activeNav), _isReadable);
  });

  test('white text is readable on a shaded white photo', () {
    const scrim = AppColors.photoScrim;
    // Text sits below the second stop.
    for (final shade in scrim.colors.skip(1)) {
      expect(_contrast(AppColors.white, shade), _isReadable);
    }
    expect(scrim.colors.last.a, lessThanOrEqualTo(0.65));
  });

  test('icons on the clear glass show over a black photo', () {
    // The lower edge of 0.60 glass, which is its faintest part.
    final glass = Color.alphaBlend(
      AppColors.white.withValues(alpha: 0.56),
      AppColors.black,
    );
    expect(_contrast(AppColors.black, glass), greaterThanOrEqualTo(3));
  });

  for (final variant in AppButtonVariant.values) {
    testWidgets('a ${variant.name} button stays readable when it is off', (
      tester,
    ) async {
      Future<Color> pumpBackground({required bool isLoading}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: AppButton(
              text: 'Out of stock',
              variant: variant,
              isLoading: isLoading,
              onPressed: isLoading ? () {} : null,
            ),
          ),
        );
        return tester
            .widget<ElevatedButton>(find.byType(ElevatedButton))
            .style!
            .backgroundColor!
            .resolve({WidgetState.disabled})!;
      }

      final disabled = await pumpBackground(isLoading: false);
      final label = tester.widget<Text>(find.text('Out of stock'));
      expect(_contrast(label.style!.color!, disabled), _isReadable);

      final loading = await pumpBackground(isLoading: true);
      final spinner = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator),
      );
      expect(_contrast(spinner.valueColor!.value!, loading), _isReadable);
    });
  }
}
