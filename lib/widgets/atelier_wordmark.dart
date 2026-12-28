import 'package:flutter/material.dart';
import '../core/di/app_scope.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_typography.dart';

/// The store name set as the brand's logo, in the capitals the shop uses.
class AtelierWordmark extends StatelessWidget {
  /// Defaults to the store name from the storefront settings.
  final String? text;
  final double fontSize;
  final Color color;
  final double letterSpacing;

  const AtelierWordmark({
    super.key,
    this.text,
    this.fontSize = 19,
    this.color = AppColors.textPrimary,
    this.letterSpacing = -0.2,
  });

  @override
  Widget build(BuildContext context) {
    final name =
        text ?? AppScope.of(context).storefrontController.settings.storeName;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        name,
        maxLines: 1,
        style: AppTypography.titleLarge.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: letterSpacing,
        ),
      ),
    );
  }
}
