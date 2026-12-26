import 'package:flutter/material.dart';
import '../../../core/di/app_scope.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../helpers/wishlist_action_helper.dart';
import '../../../models/product.dart';
import '../../../models/recommendation_models.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_image.dart';
import '../../../widgets/min_tap_area.dart';
import '../../catalog/product_list_screen.dart';
import '../product_detail_screen.dart';

class ProductRecommendations extends StatelessWidget {
  final Product currentProduct;
  final List<Product> recommendedProducts;
  final List<RecommendedProductItem>? recommendedItems;
  final Set<int>? favoriteIds;
  final ValueChanged<Product>? onToggleFavorite;
  final void Function(RecommendedProductItem item, int index)? onItemTap;

  const ProductRecommendations({
    super.key,
    required this.currentProduct,
    required this.recommendedProducts,
    this.recommendedItems,
    this.favoriteIds,
    this.onToggleFavorite,
    this.onItemTap,
  });

  List<RecommendedProductItem> _effectiveItems() {
    if (recommendedItems != null) {
      return recommendedItems!.take(6).toList(growable: false);
    }
    return recommendedProducts
        .take(6)
        .map(
          (product) => RecommendedProductItem(
            product: product,
            reason: '',
            score: 0,
            strategy: RecommendationStrategy.similar,
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final items = _effectiveItems();
    if (items.isEmpty) return const SizedBox.shrink();
    final wishlistController = AppScope.of(context).wishlistController;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STYLE WITH',
            style: AppTypography.headingSmall.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.0,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Curated pieces selected to pair naturally with this look.',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          ListenableBuilder(
            listenable: wishlistController,
            builder: (context, _) {
              return SizedBox(
                height: 284,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final rec = item.product;
                    final isFav =
                        favoriteIds?.contains(rec.id) ??
                        wishlistController.isFavorite(rec.id);
                    final caption = item.reason.isNotEmpty
                        ? item.reason
                        : 'New Season';

                    return SizedBox(
                      width: 162,
                      child: InkWell(
                        onTap: () {
                          if (onItemTap != null) {
                            onItemTap!(item, index);
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProductDetailScreen(
                                  product: rec,
                                  sourceSurface:
                                      RecommendationSurface.productSimilar,
                                  sourceProductId: currentProduct.id,
                                  sourceStrategy: item.strategy,
                                ),
                              ),
                            );
                          }
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                    child: Container(
                                      color: AppColors.surfaceSubtle,
                                      width: double.infinity,
                                      height: double.infinity,
                                      child: AppImage(
                                        imagePath: rec.images.isNotEmpty
                                            ? rec.images.first
                                            : '',
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Semantics(
                                      container: true,
                                      button: true,
                                      label: isFav
                                          ? 'Remove from wishlist'
                                          : 'Add to wishlist',
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () {
                                          if (onToggleFavorite != null) {
                                            onToggleFavorite!(rec);
                                          } else {
                                            WishlistActionHelper.toggleFavorite(
                                              context,
                                              rec,
                                            );
                                          }
                                        },
                                        child: MinTapArea(
                                          child: Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: AppColors.white.withValues(
                                                alpha: 0.9,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              isFav
                                                  ? Icons.favorite
                                                  : Icons.favorite_border,
                                              size: 16,
                                              color: isFav
                                                  ? AppColors.alertRed
                                                  : AppColors.black,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              caption,
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              rec.brand.toUpperCase(),
                              style: AppTypography.badge.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.black,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              rec.title,
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              rec.price.toCurrency(),
                              style: AppTypography.badge.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.outlined(
            text: 'EXPLORE CURATED EDIT',
            uppercase: true,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductListScreen(
                    categorySlug: currentProduct.category.isNotEmpty
                        ? currentProduct.category
                        : 'all',
                    categoryTitle: 'Recommended Collection',
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
