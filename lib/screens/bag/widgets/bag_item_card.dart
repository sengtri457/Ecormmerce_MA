import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../models/cart_item.dart';
import '../../../widgets/app_image.dart';

class BagItemCard extends StatelessWidget {
  final CartItem item;
  final bool isSelected;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onSelectedChanged;
  final ValueChanged<int>? onQuantityChanged;
  final VoidCallback? onRemove;
  final VoidCallback? onMoveToWishlist;

  const BagItemCard({
    super.key,
    required this.item,
    this.isSelected = false,
    this.onTap,
    this.onSelectedChanged,
    this.onQuantityChanged,
    this.onRemove,
    this.onMoveToWishlist,
  });

  Widget _quantityStepper() {
    final stock = item.availableStock;
    final canIncrease = item.available && item.quantity < stock.clamp(0, 99);
    // Over-stock items are unavailable but can still be reduced.
    final canDecrease =
        item.quantity > 1 &&
        (item.available || (stock > 0 && item.quantity > stock));

    Widget button(IconData icon, String tooltip, int next, bool enabled) {
      return SizedBox.square(
        dimension: 44,
        child: IconButton(
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: 18),
          color: AppColors.textPrimary,
          tooltip: tooltip,
          onPressed: enabled && onQuantityChanged != null
              ? () => onQuantityChanged!(next)
              : null,
        ),
      );
    }

    // Absorbs taps on a disabled button so they don't open the product.
    return GestureDetector(
      onTap: () {},
      excludeFromSemantics: true,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(
              Icons.remove,
              'Decrease quantity',
              // One tap brings an over-stock item down to what is left.
              item.quantity > stock ? stock : item.quantity - 1,
              canDecrease,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 24),
              child: Text(
                '${item.quantity}',
                semanticsLabel: 'Quantity ${item.quantity}',
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            button(
              Icons.add,
              'Increase quantity',
              item.quantity + 1,
              canIncrease,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemTotal = item.lineTotal;
    final displayPrice = itemTotal.toCurrency();
    final originalTotal = item.originalPrice * item.quantity;
    final variantMeta = item.colorName.isNotEmpty
        ? '${item.colorName.toUpperCase()} · SIZE: ${item.size.toUpperCase()}'
        : 'SIZE: ${item.size.toUpperCase()}';

    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.alertRed,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (onMoveToWishlist != null) const SizedBox(width: 8),
            IconButton(
              icon: const Icon(
                Icons.delete_outline,
                color: AppColors.white,
                size: 28,
              ),
              tooltip: 'Remove',
              onPressed: onRemove,
            ),
          ],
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 42),
                child: InkWell(
                  onTap: () => onSelectedChanged?.call(!isSelected),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.black
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.black
                              : AppColors.borderDark,
                          width: 1.4,
                        ),
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              size: 15,
                              color: AppColors.white,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: SizedBox(
                  width: 90,
                  height: 125,
                  child: AppImage(
                    imagePath: item.imageUrl,
                    fallbackUrl:
                        'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800&auto=format&fit=crop&q=80',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title.toUpperCase(),
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),

                    Text(
                      item.brand.toUpperCase(),
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          displayPrice,
                          style: AppTypography.headingSmall.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (originalTotal > itemTotal)
                          Text(
                            originalTotal.toCurrency(),
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              decoration: TextDecoration.lineThrough,
                              color: AppColors.placeholder,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    Text(
                      variantMeta,
                      style: AppTypography.badge.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: AppColors.textSecondary,
                      ),
                    ),

                    if (!item.available) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.alertRed.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          item.availableStock <= 0
                              ? 'OUT OF STOCK'
                              : (item.quantity > item.availableStock
                                    ? 'ONLY ${item.availableStock} IN STOCK'
                                    : 'UNAVAILABLE'),
                          style: AppTypography.badge.copyWith(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: AppColors.alertRed,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),

                    _quantityStepper(),

                    if (onMoveToWishlist != null || onRemove != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          if (onMoveToWishlist != null)
                            InkWell(
                              onTap: onMoveToWishlist,
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.bookmark_border,
                                      size: 14,
                                      color: AppColors.textPrimary,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        'MOVE TO WISHLIST',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.badge.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (onRemove != null)
                            InkWell(
                              onTap: onRemove,
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.delete_outline,
                                      size: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'REMOVE',
                                      style: AppTypography.badge.copyWith(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
