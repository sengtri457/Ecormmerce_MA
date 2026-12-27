import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';

/// Shows that checkout is the second of three steps.
class CheckoutStepHeader extends StatelessWidget {
  const CheckoutStepHeader({super.key});

  @override
  Widget build(BuildContext context) {
    const line = Expanded(
      child: Divider(
        color: AppColors.borderDark,
        indent: AppSpacing.sm,
        endIndent: AppSpacing.sm,
      ),
    );

    return Semantics(
      container: true,
      label: 'Step 2 of 3: Checkout. Bag is done, Confirmed is next.',
      excludeSemantics: true,
      child: Row(
        children: [
          _step('Bag', Icons.check_circle, AppColors.textSecondary),
          line,
          _step('Checkout', Icons.radio_button_checked, AppColors.black),
          line,
          _step('Confirmed', Icons.radio_button_off, AppColors.textMuted),
        ],
      ),
    );
  }

  Widget _step(String label, IconData icon, Color color) => Flexible(
    flex: 0,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Icon(icon, size: 18, color: color),
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: color,
            fontWeight: color == AppColors.black
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ),
      ],
    ),
  );
}
