import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../models/product.dart';
import '../../../models/wishlist_item.dart';
import '../../../widgets/app_image.dart';
import '../../../widgets/min_tap_area.dart';
import 'size_picker_bottom_sheet.dart';

class WishlistItemCard extends StatelessWidget {
  final WishlistItem item;

  /// Null when the shopper has not picked one yet.
  final ProductVariant? selectedVariant;
  final bool isSelected;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onSelectedChanged;
  final ValueChanged<SelectedVariantResult>? onVariantSelected;
  final VoidCallback? onGoToBag;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveToBag;

  const WishlistItemCard({
    super.key,
    required this.item,
    this.selectedVariant,
    this.isSelected = false,
    this.onTap,
    this.onSelectedChanged,
    this.onVariantSelected,
    this.onGoToBag,
    this.onRemove,
    this.onMoveToBag,
  });

  Future<void> _openSizePicker(
    BuildContext context,
    ProductVariant? effectiveVariant, {
    bool addToBag = false,
  }) async {
    final result = await SizePickerBottomSheet.showForVariant(
      context,
      product: item.toProduct(),
      initialSize: effectiveVariant?.size,
      initialColor: effectiveVariant?.colorName,
      onGoToBag: onGoToBag,
      addToBagOnConfirm: false,
      requireInStock: addToBag,
      confirmButtonText: addToBag ? 'ADD TO BAG' : 'SELECT SIZE',
    );
    if (result != null) {
      onVariantSelected?.call(result);
      if (addToBag) onMoveToBag?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveVariant = selectedVariant ?? item.resolveVariant();
    final effectivePrice = item.effectivePriceFor(effectiveVariant);
    final isVariantOutOfStock =
        !item.inStock ||
        (effectiveVariant != null && !effectiveVariant.inStock);
    final hasMultipleColors = item.availableColors.length > 1;
    final needsChoice = item.hasOptions && selectedVariant == null;
    final pickerLabel = needsChoice
        ? (hasMultipleColors ? 'CHOOSE COLOR & SIZE' : 'CHOOSE SIZE')
        : _buildVariantLabel(effectiveVariant, hasMultipleColors);

    return Dismissible(
      key: ValueKey('wishlist_${item.productId}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.alertRed,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(
          Icons.delete_outline,
          color: AppColors.white,
          size: 28,
        ),
      ),
      confirmDismiss: (direction) async {
        if (onRemove != null) {
          onRemove!();
          return false;
        }
        return true;
      },
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(5, 12, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 39, right: 1),
                    child: Semantics(
                      container: true,
                      label: 'Select ${item.title}',
                      checked: isSelected,
                      child: InkWell(
                        onTap: () => onSelectedChanged?.call(!isSelected),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: MinTapArea(
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.black
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                AppRadius.micro,
                              ),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.black
                                    : AppColors.placeholder,
                                width: 1.4,
                              ),
                            ),
                            child: isSelected
                                ? const Icon(
                                    Icons.check,
                                    size: 14,
                                    color: AppColors.white,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),

                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 95,
                      height: 130,
                      child: AppImage(
                        imagePath: item.primaryImageUrl ?? '',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.brand.toUpperCase(),
                                style: AppTypography.badge.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  color: AppColors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (onRemove != null)
                              // Room for the remove button drawn on top.
                              const SizedBox(width: 24, height: 24),
                          ],
                        ),
                        const SizedBox(height: 3),

                        Text(
                          item.title,
                          style: AppTypography.headingSmall.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),

                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              effectivePrice.toCurrency(),
                              style: AppTypography.headingSmall.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (item.originalPrice > effectivePrice) ...[
                              Text(
                                item.originalPrice.toCurrency(),
                                style: AppTypography.bodySmall.copyWith(
                                  fontSize: 12,
                                  decoration: TextDecoration.lineThrough,
                                  color: AppColors.placeholder,
                                ),
                              ),
                              if (item.discountPercent > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.tagBg,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  child: Text(
                                    '-${item.discountPercent}%',
                                    style: AppTypography.badge.copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.saleRed,
                                    ),
                                  ),
                                ),
                            ],
                          ],
                        ),

                        if (isVariantOutOfStock ||
                            (!needsChoice &&
                                effectiveVariant != null &&
                                effectiveVariant.stockQuantity > 0 &&
                                effectiveVariant.stockQuantity <= 5)) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isVariantOutOfStock
                                  ? AppColors.alertRed.withValues(alpha: 0.1)
                                  : AppColors.terracotta.withValues(
                                      alpha: 0.12,
                                    ),
                              borderRadius: BorderRadius.circular(
                                AppRadius.micro,
                              ),
                            ),
                            child: Text(
                              isVariantOutOfStock
                                  ? 'OUT OF STOCK'
                                  : 'ONLY ${effectiveVariant!.stockQuantity} LEFT',
                              style: AppTypography.badge.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: isVariantOutOfStock
                                    ? AppColors.alertRed
                                    : AppColors.terracotta,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),

                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: 8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 165,
                                ),
                                child: InkWell(
                                  onTap: () => _openSizePicker(
                                    context,
                                    effectiveVariant,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.sm,
                                  ),
                                  child: MinTapArea(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceLight,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.sm,
                                        ),
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              pickerLabel,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.badge
                                                  .copyWith(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                    letterSpacing: 0.5,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.keyboard_arrow_down,
                                            size: 14,
                                            color: AppColors.textSecondary,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  if (onMoveToBag == null ||
                                      (needsChoice && !isVariantOutOfStock)) {
                                    _openSizePicker(
                                      context,
                                      effectiveVariant,
                                      addToBag: onMoveToBag != null,
                                    );
                                  } else {
                                    onMoveToBag!();
                                  }
                                },
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: MinTapArea(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isVariantOutOfStock
                                          ? AppColors.surfaceSubtle
                                          : AppColors.black,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.shopping_bag_outlined,
                                          size: 13,
                                          color: isVariantOutOfStock
                                              ? AppColors.placeholder
                                              : AppColors.white,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            'ADD TO BAG',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.badge.copyWith(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: isVariantOutOfStock
                                                  ? AppColors.placeholder
                                                  : AppColors.white,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (onRemove != null)
              Positioned(
                top: 2,
                right: 6,
                child: IconButton(
                  tooltip: 'Remove from wishlist',
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(44),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(
                    Icons.close,
                    size: 16,
                    color: AppColors.placeholder,
                  ),
                  onPressed: onRemove,
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _buildVariantLabel(
    ProductVariant? effectiveVariant,
    bool hasMultipleColors,
  ) {
    if (effectiveVariant != null) {
      if (hasMultipleColors && effectiveVariant.colorName.isNotEmpty) {
        return '${effectiveVariant.colorName.toUpperCase()} · ${effectiveVariant.size}';
      }
      if (effectiveVariant.size.isNotEmpty) {
        return 'SIZE: ${effectiveVariant.size}';
      }
    }
    if (item.availableSizes.isNotEmpty) {
      return 'SIZE: ${item.availableSizes.first}';
    }
    return 'SIZE';
  }
}
