import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Brand colors that Material's ColorScheme has no role for.
@immutable
class AtelierThemeTokens extends ThemeExtension<AtelierThemeTokens> {
  final Color studioBackdrop;
  final Color hairline;
  final Color editorialCanvas;
  final Color accent;
  final Color sale;

  const AtelierThemeTokens({
    this.studioBackdrop = AppColors.surfaceSubtle,
    this.hairline = AppColors.border,
    this.editorialCanvas = AppColors.background,
    this.accent = AppColors.terracotta,
    this.sale = AppColors.saleRed,
  });

  @override
  AtelierThemeTokens copyWith({
    Color? studioBackdrop,
    Color? hairline,
    Color? editorialCanvas,
    Color? accent,
    Color? sale,
  }) => AtelierThemeTokens(
    studioBackdrop: studioBackdrop ?? this.studioBackdrop,
    hairline: hairline ?? this.hairline,
    editorialCanvas: editorialCanvas ?? this.editorialCanvas,
    accent: accent ?? this.accent,
    sale: sale ?? this.sale,
  );

  @override
  AtelierThemeTokens lerp(AtelierThemeTokens? other, double t) {
    if (other == null) return this;
    return AtelierThemeTokens(
      studioBackdrop: Color.lerp(studioBackdrop, other.studioBackdrop, t)!,
      hairline: Color.lerp(hairline, other.hairline, t)!,
      editorialCanvas: Color.lerp(editorialCanvas, other.editorialCanvas, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      sale: Color.lerp(sale, other.sale, t)!,
    );
  }
}
