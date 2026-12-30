import 'dart:ui';

import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';

/// Multi-layer frosted glass container tuned for light-mode contrast.
/// Use [AtelierGlassSurface.lightweight] inside scrolling lists/grids to avoid
/// per-card [BackdropFilter] GPU overhead.
class AtelierGlassSurface extends StatelessWidget {
  /// For dark icons over a photo. Text needs the default [opacity].
  static const double iconOpacity = 0.6;

  final Widget child;
  final double borderRadius;
  final BorderRadius? customBorderRadius;
  final double blurSigma;
  final double opacity;
  final bool blurEnabled;
  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;
  final Color tintColor;
  final bool showShadow;

  const AtelierGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.capsule,
    this.customBorderRadius,
    this.blurSigma = 24,
    this.opacity = 0.82,
    this.blurEnabled = true,
    this.padding,
    this.height,
    this.width,
    this.tintColor = AppColors.background,
    this.showShadow = true,
  });

  const AtelierGlassSurface.lightweight({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.circular,
    this.customBorderRadius,
    this.opacity = 0.86,
    this.padding,
    this.height,
    this.width,
    this.tintColor = AppColors.white,
    this.showShadow = true,
  }) : blurSigma = 0,
       blurEnabled = false;

  @override
  Widget build(BuildContext context) {
    final radius = customBorderRadius ?? BorderRadius.circular(borderRadius);
    final topAlpha = (opacity + 0.04).clamp(0.0, 1.0);
    final bottomAlpha = (opacity - 0.04).clamp(0.0, 1.0);

    final decoration = BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          tintColor.withValues(alpha: topAlpha),
          tintColor.withValues(alpha: bottomAlpha),
        ],
      ),
      border: Border.all(
        color: AppColors.white.withValues(alpha: 0.80),
        width: 1.0,
      ),
    );

    Widget content = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: decoration,
      child: child,
    );

    if (blurEnabled && blurSigma > 0) {
      content = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    }

    if (!showShadow) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: content,
    );
  }
}
