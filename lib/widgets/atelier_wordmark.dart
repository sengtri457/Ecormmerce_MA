import 'package:flutter/material.dart';
import '../core/di/app_scope.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_typography.dart';

/// The hanger logo beside the store name, in the capitals the shop uses.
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
    final logoHeight = fontSize * 1.5;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/logo_mark.png',
            width: logoHeight * 325 / 224,
            height: logoHeight,
            // Brown and black get lost on a photo, so go white with the name.
            color: color == AppColors.white ? color : null,
            filterQuality: FilterQuality.medium,
            excludeFromSemantics: true,
          ),
          SizedBox(width: fontSize * 0.4),
          Text(
            name,
            maxLines: 1,
            style: AppTypography.titleLarge.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: letterSpacing,
            ),
          ),
        ],
      ),
    );
  }
}
