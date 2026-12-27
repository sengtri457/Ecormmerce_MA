import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';
import '../helpers/color_extensions.dart';
import '../helpers/currency_helper.dart';
import '../models/product.dart';
import 'app_image.dart';
import 'app_rating_stars.dart';
import 'horizontal_product_card.dart';
import 'wishlist_heart_button.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback? onTap;
  final bool isHorizontal;

  /// Names the list this card is in, so its photo can fly to the product page.
  /// One product can be in several lists at once and each needs its own tag.
  final String? heroScope;

  /// Shows a + button. It spins until the future completes.
  final AsyncCallback? onQuickAdd;

  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.isHorizontal = false,
    this.heroScope,
    this.onQuickAdd,
  });

  static String heroTagFor(String scope, Product product) =>
      'hero_${scope}_${product.id}';

  /// The height that fits a 3:4 photo and every line of text below it.
  static double heightFor(BuildContext context, double width) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return width * 4 / 3 + 42 + 68 * textScale;
  }

  @override
  Widget build(BuildContext context) {
    if (isHorizontal) {
      return HorizontalProductCard(product: product, onTap: onTap);
    }

    final heroScope = this.heroScope;
    final onQuickAdd = this.onQuickAdd;
    Widget photo = ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ColoredBox(
        color: AppColors.surfaceSubtle,
        child: AppImage(
          imagePath: product.images.firstOrNull ?? '',
          fallbackUrl: product.images.elementAtOrNull(1),
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
        ),
      ),
    );
    if (heroScope != null) {
      photo = Hero(tag: heroTagFor(heroScope, product), child: photo);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              child: SizedBox(
                width: double.infinity,
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Stack(
                    children: [
                      Positioned.fill(child: photo),
                      Positioned(
                        top: AppSpacing.sm,
                        left: AppSpacing.sm,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.xs,
                          children: [
                            if (product.isNew) _tag('NEW', AppColors.black),
                            if (product.discountPercent > 0)
                              _tag(
                                '-${product.discountPercent}%',
                                AppColors.saleRed,
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: WishlistHeartButton(product: product),
                      ),
                      if (onQuickAdd != null)
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: _QuickAddButton(
                            label: 'Quick add ${product.title}',
                            onPressed: onQuickAdd,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (product.colors.length > 1) ...[
              _buildSwatches(),
              const SizedBox(height: 6),
            ],
            Text(
              product.brand.toUpperCase(),
              style: AppTypography.formLabel.copyWith(
                color: AppColors.textMuted,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              product.title,
              style: AppTypography.headingSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSpacing.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Text(
                    product.price.toCurrency(),
                    style: AppTypography.price(),
                  ),
                  if (product.originalPrice > product.price) ...[
                    const SizedBox(width: 6),
                    Text(
                      product.originalPrice.toCurrency(),
                      style: AppTypography.price(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: AppColors.placeholder,
                      ).copyWith(decoration: TextDecoration.lineThrough),
                    ),
                  ],
                ],
              ),
            ),
            if (product.reviewCount > 0) ...[
              const SizedBox(height: AppSpacing.xs),
              AppRatingStars.compact(
                rating: product.userRating ?? product.rating,
                reviewCount: product.reviewCount,
                starSize: 12,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tag(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
    child: Text(
      text,
      style: AppTypography.badge.copyWith(color: AppColors.white),
    ),
  );

  Widget _buildSwatches() {
    final hidden = product.colors.length - 4;
    return Semantics(
      label: '${product.colors.length} colors',
      excludeSemantics: true,
      child: SizedBox(
        height: 12,
        child: Row(
          spacing: 5,
          children: [
            for (final color in product.colors.take(4))
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color.hex.toColor(),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderDark),
                ),
              ),
            if (hidden > 0)
              Text(
                '+$hidden',
                textScaler: TextScaler.noScaling,
                style: AppTypography.badge.copyWith(
                  color: AppColors.textMuted,
                  letterSpacing: 0,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddButton extends StatefulWidget {
  final String label;
  final AsyncCallback onPressed;

  const _QuickAddButton({required this.label, required this.onPressed});

  @override
  State<_QuickAddButton> createState() => _QuickAddButtonState();
}

class _QuickAddButtonState extends State<_QuickAddButton> {
  bool _isBusy = false;

  Future<void> _press() async {
    setState(() => _isBusy = true);
    try {
      await widget.onPressed();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: !_isBusy,
      label: widget.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          // A disabled InkWell would pass the tap on to the card.
          onTap: _isBusy ? () {} : _press,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                child: _isBusy
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: AppColors.black,
                        ),
                      )
                    : const Icon(Icons.add, size: 18, color: AppColors.black),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
