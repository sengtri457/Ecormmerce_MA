import 'package:flutter/material.dart';
import 'app_colors.dart';

/// The only text styles in the app: 28, 22, 18, 16, 14 and 12, plus 11 for
/// tags and nav labels. Pick a style by role and change its color or weight,
/// not its size.
class AppTypography {
  /// Declared in pubspec.yaml with every weight the app uses (400, 500, 600),
  /// so copyWith(fontWeight: ...) picks the real file, not a thickened one.
  static const fontFamily = 'InstrumentSans';

  static TextStyle _style(
    double size,
    FontWeight weight,
    double height, {
    Color? color = AppColors.textPrimary,
    // Set on every style, because Material otherwise adds its own and the text
    // looks loose.
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color,
    letterSpacing: letterSpacing,
  );

  // Titles
  static final TextStyle displayLarge = _style(
    28,
    FontWeight.w600,
    1.15,
    letterSpacing: -0.6,
  );
  static final TextStyle displayMedium = _style(
    22,
    FontWeight.w600,
    1.2,
    letterSpacing: -0.4,
  );
  static final TextStyle displaySmall = _style(
    18,
    FontWeight.w600,
    1.25,
    letterSpacing: -0.2,
  );

  // Screen titles, section headings and row titles
  static final TextStyle headingMedium = _style(16, FontWeight.w600, 1.3);
  static final TextStyle headingSmall = _style(14, FontWeight.w600, 1.35);

  // Body & details
  static final TextStyle bodyLarge = _style(16, FontWeight.w400, 1.5);
  static final TextStyle bodyMedium = _style(
    14,
    FontWeight.w400,
    1.45,
    color: AppColors.textSecondary,
  );
  static final TextStyle bodySmall = _style(
    12,
    FontWeight.w400,
    1.35,
    color: AppColors.textMuted,
  );

  /// Prices and totals. The digits share one width, so amounts line up.
  static TextStyle price({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w600,
    Color color = AppColors.textPrimary,
  }) => _style(
    fontSize,
    fontWeight,
    1.2,
    color: color,
  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  // Labels above inputs and option groups
  static final TextStyle formLabel = _style(14, FontWeight.w500, 1.2);

  static final TextStyle button = _style(
    16,
    FontWeight.w600,
    1.2,
    color: AppColors.white,
  );

  // Tags, count badges and nav labels
  static final TextStyle badge = _style(11, FontWeight.w600, 1.15, color: null);
}
