import 'package:flutter/material.dart';

class AppColors {
  // Primary Palette
  static const Color black = Color(0xFF111111);
  static const Color darkGrey = Color(0xFF27272A);
  static const Color white = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFFAF9F6);
  static const Color surfaceLight = Color(0xFFF6F4F0);
  static const Color surfaceSubtle = Color(0xFFF2EFEA);
  static const Color activeNav = Color(0xFF864433);

  // Borders & Dividers
  static const Color border = Color(0xFFE8E4DD);
  static const Color borderLight = Color(0xFFEFECE6);
  static const Color borderDark = Color(0xFFD5CFC4);

  // Text colors below are at least 4.5:1 on white, background, surfaceLight,
  // surfaceSubtle and tagBg. See test/audit/accessibility_contrast_test.dart.

  // Muted & Placeholder Text
  static const Color textPrimary = Color(0xFF111111);
  static const Color textSecondary = Color(0xFF4A4A52);
  static const Color textMuted = Color(0xFF57534E);
  static const Color placeholder = Color(0xFF615D58);

  // Accents & Badges
  static const Color terracotta = Color(0xFF864433);
  // Errors, out of stock and destructive actions only. Discounts use saleRed.
  static const Color alertRed = Color(0xFFC62828);
  static const Color success = Color(0xFF1F6F4A);
  static const Color saleRed = Color(0xFFB43B2A);
  static const Color softRose = Color(0xFFF9B8B8);
  static const Color tagBg = Color(0xFFFBF1EE);

  // Rating Stars
  static const Color starGold = Color(0xFFE5A93C);
  static const Color starUnrated = Color(0xFFD1D5DB);

  // Social Brands
  static const Color googleBlue = Color(0xFF4285F4);

  // Darkens photos behind white text
  static const LinearGradient photoScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x26000000), Color(0x8C000000), Color(0xCC000000)],
    stops: [0, 0.4, 1],
  );
}
