import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/category_item.dart';
import '../../../widgets/app_image.dart';

class CategoryPillarsGrid extends StatelessWidget {
  final List<CategoryItem> categories;
  final void Function(CategoryItem category) onCategoryTap;
  final VoidCallback onNewInTap;

  const CategoryPillarsGrid({
    super.key,
    required this.categories,
    required this.onCategoryTap,
    required this.onNewInTap,
  });

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      ...categories.map((cat) {
        return _buildGridCard(
          title: cat.name,
          subtitle: cat.itemCount > 0
              ? '${cat.itemCount} ${cat.itemCount == 1 ? 'item' : 'items'}'
              : null,
          image: cat.image,
          onTap: () => onCategoryTap(cat),
        );
      }),
      _buildGridCard(
        title: 'New in',
        image: 'assets/images/products/image1.jpg',
        onTap: onNewInTap,
      ),
    ];

    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 0.85,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: cards,
    );
  }

  Widget _buildGridCard({
    required String title,
    String? subtitle,
    required String image,
    String? fallback,
    required VoidCallback onTap,
  }) {
    final hasPhoto = image.isNotEmpty;
    final ink = hasPhoto ? AppColors.white : AppColors.textPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: hasPhoto ? null : Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto) ...[
              AppImage(
                imagePath: image,
                fallbackUrl: fallback,
                fit: BoxFit.cover,
                errorWidget: const ColoredBox(color: AppColors.black),
              ),
              Container(
                decoration: const BoxDecoration(gradient: AppColors.photoScrim),
              ),
            ],
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.displaySmall.copyWith(color: ink),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(color: ink),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
