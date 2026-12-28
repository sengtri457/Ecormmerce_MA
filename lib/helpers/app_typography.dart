import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTypography {
  /// Both fonts are declared in pubspec.yaml with every weight the app uses, so
  /// copyWith(fontWeight: ...) picks the real bold file, not a thickened one.
  static const inter = 'Inter';
  static const playfair = 'PlayfairDisplay';

  // Editorial titles
  static TextStyle displayLarge = TextStyle(
    fontFamily: playfair,
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.15,
    letterSpacing: -0.4,
  );

  static TextStyle displayMedium = TextStyle(
    fontFamily: playfair,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: -0.2,
  );

  static TextStyle displaySmall = TextStyle(
    fontFamily: playfair,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.1,
  );

  // Interface headings. Each style sets its letter spacing, because Material
  // otherwise adds its own and the text looks loose.
  static TextStyle titleLarge = TextStyle(
    fontFamily: inter,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.4,
  );

  static TextStyle headingLarge = TextStyle(
    fontFamily: inter,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.2,
  );

  static TextStyle headingMedium = TextStyle(
    fontFamily: inter,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.3,
    letterSpacing: 0,
  );

  static TextStyle headingSmall = TextStyle(
    fontFamily: inter,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.35,
    letterSpacing: 0,
  );

  // Body & Details
  static TextStyle bodyLarge = TextStyle(
    fontFamily: inter,
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
    letterSpacing: 0,
  );

  static TextStyle bodyMedium = TextStyle(
    fontFamily: inter,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.45,
    letterSpacing: 0,
  );

  static TextStyle bodySmall = TextStyle(
    fontFamily: inter,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.35,
    letterSpacing: 0,
  );

  /// Prices and totals. The digits share one width, so amounts line up.
  static TextStyle price({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppColors.textPrimary,
  }) => TextStyle(
    fontFamily: inter,
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: 1.2,
    letterSpacing: 0,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  // Uppercase Form Labels
  static TextStyle formLabel = TextStyle(
    fontFamily: inter,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: 1.0,
  );

  // Buttons & CTAs
  static TextStyle button = TextStyle(
    fontFamily: inter,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.white,
    height: 1.2,
    letterSpacing: 1.2,
  );

  // Small Badges / Micro Text
  static TextStyle badge = TextStyle(
    fontFamily: inter,
    fontSize: 10,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: 0.5,
  );
}
