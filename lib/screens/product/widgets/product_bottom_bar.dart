import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/min_tap_area.dart';

/// Bottom bar with size selector, quantity stepper and Add to Bag button.
class ProductBottomBar extends StatelessWidget {
  final int quantity;
  final String selectedSize;
  final bool isOneSize;
  final bool isOutOfStock;
  final bool isLoading;
  final bool isUnavailable;
  final int? maxQuantity;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onAddToBag;
  final VoidCallback onOpenSizePicker;

  const ProductBottomBar({
    super.key,
    required this.quantity,
    required this.selectedSize,
    this.isOneSize = false,
    this.isOutOfStock = false,
    this.isLoading = false,
    this.isUnavailable = false,
    this.maxQuantity,
    required this.onIncrement,
    required this.onDecrement,
    required this.onAddToBag,
    required this.onOpenSizePicker,
  });

  Widget _stepButton({
    required IconData icon,
    required String label,
    required BorderRadius borderRadius,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      container: true,
      button: true,
      enabled: onTap != null,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          child: MinTapArea(
            child: Icon(
              icon,
              size: 16,
              color: onTap != null ? AppColors.black : AppColors.placeholder,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isBlocked = isUnavailable || isOutOfStock;
    final canIncrement =
        !isBlocked && (maxQuantity == null || quantity < maxQuantity!);
    final canDecrement = !isBlocked && quantity > 1;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: const Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            InkWell(
              onTap: onOpenSizePicker,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  border: Border.all(color: AppColors.border, width: 1.0),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 72),
                      child: Text(
                        isOneSize ? 'OS' : selectedSize,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                border: Border.all(color: AppColors.border, width: 1.0),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  _stepButton(
                    icon: Icons.remove,
                    label: 'Decrease quantity',
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(AppRadius.sm),
                    ),
                    onTap: canDecrement ? onDecrement : null,
                  ),
                  SizedBox(
                    width: 20,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$quantity',
                        semanticsLabel: 'Quantity $quantity',
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  _stepButton(
                    icon: Icons.add,
                    label: 'Increase quantity',
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(AppRadius.sm),
                    ),
                    onTap: canIncrement ? onIncrement : null,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppButton(
                text: isUnavailable
                    ? 'UNAVAILABLE'
                    : (isOutOfStock ? 'OUT OF STOCK' : 'ADD TO BAG'),
                isLoading: isLoading,
                // Narrow phones need the room for the label.
                icon: isBlocked || MediaQuery.sizeOf(context).width < 360
                    ? null
                    : const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.white,
                        size: 18,
                      ),
                height: 48,
                onPressed: isBlocked ? null : onAddToBag,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
