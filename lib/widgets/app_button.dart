import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';

enum AppButtonVariant { primary, secondary, outlined }

class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool isLoading;
  final Widget? icon;
  final double? width;
  final double height;
  final double borderRadius;
  final Color? borderColor;
  final bool uppercase;
  final double? fontSize;

  /// Shows [successText] in green for as long as it is true.
  final bool isSuccess;
  final String successText;

  const AppButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.icon,
    this.width,
    this.height = 52.0,
    this.borderRadius = AppRadius.capsule,
    this.borderColor,
    this.uppercase = true,
    this.fontSize,
    this.isSuccess = false,
    this.successText = 'ADDED ✓',
  });

  factory AppButton.outlined({
    Key? key,
    required String text,
    required VoidCallback? onPressed,
    double? width,
    double height = 46.0,
    double borderRadius = AppRadius.control,
    Color? borderColor,
    bool uppercase = false,
    Widget? icon,
    bool isLoading = false,
  }) {
    return AppButton(
      key: key,
      text: text,
      onPressed: onPressed,
      variant: AppButtonVariant.outlined,
      width: width,
      height: height,
      borderRadius: borderRadius,
      borderColor: borderColor,
      uppercase: uppercase,
      icon: icon,
      isLoading: isLoading,
    );
  }

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color textColor;
    BorderSide borderSide;

    Color overlayColor;

    switch (variant) {
      case AppButtonVariant.primary:
        bgColor = AppColors.black;
        textColor = AppColors.white;
        borderSide = BorderSide.none;
        overlayColor = AppColors.white.withValues(alpha: 0.12);
        break;
      case AppButtonVariant.secondary:
        bgColor = AppColors.surfaceLight;
        textColor = AppColors.black;
        borderSide = BorderSide.none;
        overlayColor = AppColors.black.withValues(alpha: 0.05);
        break;
      case AppButtonVariant.outlined:
        bgColor = Colors.transparent;
        textColor = AppColors.black;
        borderSide = BorderSide(
          color: borderColor ?? AppColors.borderDark,
          width: 1.0,
        );
        overlayColor = AppColors.black.withValues(alpha: 0.04);
        break;
    }

    // The label sets its own color, so the disabled one has to be set here too.
    if (onPressed == null && !isLoading) {
      bgColor = AppColors.surfaceSubtle;
      textColor = AppColors.textMuted;
    }

    if (isSuccess) {
      bgColor = AppColors.success;
      textColor = AppColors.white;
    }

    final label = isSuccess ? successText : text;
    final displayText = uppercase ? label.toUpperCase() : label;

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading || isSuccess ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: textColor,
          disabledBackgroundColor: bgColor,
          disabledForegroundColor: textColor,
          elevation: 0,
          shadowColor: Colors.transparent,
          overlayColor: overlayColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            side: borderSide,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        ),
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutCubic,
          child: KeyedSubtree(
            key: ValueKey(isSuccess),
            child: isLoading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(textColor),
                    ),
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null && !isSuccess) ...[
                          icon!,
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Text(
                          displayText,
                          style: AppTypography.button.copyWith(
                            color: textColor,
                            fontSize: fontSize ?? (uppercase ? 13 : 14),
                            fontWeight: FontWeight.w600,
                            letterSpacing: uppercase ? 1.2 : 0.4,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
