import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  /// Every font the app uses. Each needs its file in assets/google_fonts/,
  /// otherwise it is downloaded while the app runs.
  static List<TextStyle> get all => [
    displayLarge,
    displayMedium,
    displaySmall,
    headingLarge,
    headingMedium,
    headingSmall,
    bodyLarge,
    bodyMedium,
    bodySmall,
    price(),
    formLabel,
    button,
    badge,
    GoogleFonts.inter(fontWeight: FontWeight.w500), // Material's own labels
  ];

  /// Loads the fonts before the first screen, so text does not shift later.
  static Future<void> loadFonts() async {
    try {
      await GoogleFonts.pendingFonts(all).timeout(const Duration(seconds: 3));
    } catch (_) {
      // Start with the system font rather than not at all.
    }
  }

  // Editorial titles
  static TextStyle displayLarge = GoogleFonts.playfairDisplay(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.15,
    letterSpacing: -0.4,
  );

  static TextStyle displayMedium = GoogleFonts.playfairDisplay(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: -0.2,
  );

  static TextStyle displaySmall = GoogleFonts.playfairDisplay(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.1,
  );

  // Interface headings
  static TextStyle headingLarge = GoogleFonts.inter(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.25,
    letterSpacing: -0.2,
  );

  static TextStyle headingMedium = GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.3,
  );

  static TextStyle headingSmall = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.35,
  );

  // Body & Details
  static TextStyle bodyLarge = GoogleFonts.inter(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.5,
  );

  static TextStyle bodyMedium = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.45,
  );

  static TextStyle bodySmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    height: 1.35,
  );

  /// Prices and totals. The digits share one width, so amounts line up.
  static TextStyle price({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AppColors.textPrimary,
  }) => GoogleFonts.inter(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: 1.2,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  // Uppercase Form Labels
  static TextStyle formLabel = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.2,
    letterSpacing: 1.0,
  );

  // Buttons & CTAs
  static TextStyle button = GoogleFonts.inter(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.white,
    height: 1.2,
    letterSpacing: 1.2,
  );

  // Small Badges / Micro Text
  static TextStyle badge = GoogleFonts.inter(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: 0.5,
  );
}
