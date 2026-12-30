import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../widgets/app_button.dart';

/// Bottom bar with the chosen size and the Add to Bag button.
class ProductBottomBar extends StatelessWidget {
  /// Null when a size still has to be picked.
  final String? selectedSize;
  final bool isOneSize;
  final bool isOutOfStock;
  final bool isLoading;
  final bool isUnavailable;

  /// Confirms on the button that the item is in the bag.
  final bool isSuccess;
  final double? unitPrice;
  final VoidCallback onAddToBag;
  final VoidCallback onOpenSizePicker;

  const ProductBottomBar({
    super.key,
    required this.selectedSize,
    this.isOneSize = false,
    this.isOutOfStock = false,
    this.isLoading = false,
    this.isUnavailable = false,
    this.isSuccess = false,
    this.unitPrice,
    required this.onAddToBag,
    required this.onOpenSizePicker,
  });

  @override
  Widget build(BuildContext context) {
    final size = selectedSize;
    final isBlocked = isUnavailable || isOutOfStock;
    final price = unitPrice;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            InkWell(
              onTap: onOpenSizePicker,
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.borderDark),
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 92),
                      child: Text(
                        size == null
                            ? 'Choose size'
                            : isOneSize || size.isEmpty
                            ? 'One size'
                            : 'Size $size',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.headingSmall,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppButton(
                text: isUnavailable
                    ? 'Unavailable'
                    : isOutOfStock
                    ? 'Out of stock'
                    : price == null
                    ? 'Add to bag'
                    : 'Add to bag · ${price.toCurrency()}',
                isLoading: isLoading,
                isSuccess: isSuccess,
                onPressed: isBlocked ? null : onAddToBag,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
