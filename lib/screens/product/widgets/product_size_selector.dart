import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';

/// Inline size chips. Sizes in [unavailableSizes] are struck through but can
/// still be tapped, so the bottom bar can say why they cannot be bought.
class ProductSizeSelector extends StatelessWidget {
  final List<String> sizes;
  final Set<String> unavailableSizes;
  final String selectedSize;
  final bool isOneSize;
  final bool isLoading;
  final ValueChanged<String> onSizeSelected;
  final VoidCallback onOpenSizeGuide;

  const ProductSizeSelector({
    super.key,
    required this.sizes,
    this.unavailableSizes = const {},
    required this.selectedSize,
    required this.isOneSize,
    this.isLoading = false,
    required this.onSizeSelected,
    required this.onOpenSizeGuide,
  });

  static const double _chipSize = 44;

  @override
  Widget build(BuildContext context) {
    if (sizes.isEmpty && !isLoading) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'SIZE',
                  style: AppTypography.formLabel.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenSizeGuide,
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(
                  'Size Guide',
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 12,
                    decoration: TextDecoration.underline,
                    fontWeight: FontWeight.w600,
                    color: AppColors.black,
                  ),
                ),
              ),
            ],
          ),
          // Holds the row's height until the sizes are known.
          if (sizes.isEmpty)
            const SizedBox(height: _chipSize)
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: sizes.map(_buildChip).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildChip(String size) {
    final isSelected = size.toLowerCase() == selectedSize.toLowerCase();
    final isUnavailable = unavailableSizes.contains(size);
    final label = isOneSize ? 'ONE SIZE' : size;
    final color = isSelected
        ? AppColors.white
        : (isUnavailable ? AppColors.textSecondary : AppColors.textPrimary);

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected
            ? AppColors.black
            : (isUnavailable ? AppColors.surfaceLight : AppColors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          side: BorderSide(
            color: isSelected ? AppColors.black : AppColors.borderDark,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onSizeSelected(size);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: _chipSize,
              minHeight: _chipSize,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  label,
                  semanticsLabel: isUnavailable ? '$label, unavailable' : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.badge.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                    decoration: isUnavailable
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: color,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
