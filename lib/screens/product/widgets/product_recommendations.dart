import 'package:flutter/material.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/quick_add_helper.dart';
import '../../../models/product.dart';
import '../../../models/recommendation_models.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/product_card.dart';
import '../../catalog/product_list_screen.dart';
import '../product_detail_screen.dart';

class ProductRecommendations extends StatelessWidget {
  final Product currentProduct;
  final List<Product> recommendedProducts;
  final List<RecommendedProductItem>? recommendedItems;
  final void Function(RecommendedProductItem item, int index)? onItemTap;

  const ProductRecommendations({
    super.key,
    required this.currentProduct,
    required this.recommendedProducts,
    this.recommendedItems,
    this.onItemTap,
  });

  static const _heading = 'Style with';

  /// Includes the open product, because each product page has such a list.
  static String heroScopeFor(Product current) => 'pdp_${current.id}_similar';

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
    final heroScope = heroScopeFor(currentProduct);
    const cardWidth = 162.0;
    final hasCaptions = items.any((i) => i.reasonUnder(_heading).isNotEmpty);
    final captionHeight = hasCaptions
        ? MediaQuery.textScalerOf(context).scale(20)
        : 0.0;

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
          Text(_heading, style: AppTypography.displayMedium),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Pieces that go well with this one.',
            style: AppTypography.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            height: ProductCard.heightFor(context, cardWidth) + captionHeight,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) {
                final item = items[index];
                final product = item.product;
                return SizedBox(
                  width: cardWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: captionHeight,
                        child: Text(
                          item.reasonUnder(_heading),
                          style: AppTypography.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        child: ProductCard(
                          product: product,
                          heroScope: heroScope,
                          onQuickAdd: () =>
                              QuickAddHelper.open(context, product),
                          onTap: () {
                            if (onItemTap != null) {
                              onItemTap!(item, index);
                              return;
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProductDetailScreen(
                                  product: product,
                                  heroTag: ProductCard.heroTagFor(
                                    heroScope,
                                    product,
                                  ),
                                  sourceSurface:
                                      RecommendationSurface.productSimilar,
                                  sourceProductId: currentProduct.id,
                                  sourceStrategy: item.strategy,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton.outlined(
            text: 'View all',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductListScreen(
                    categorySlug: currentProduct.category.isNotEmpty
                        ? currentProduct.category
                        : 'all',
                    categoryTitle: 'Recommended collection',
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
