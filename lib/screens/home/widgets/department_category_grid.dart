import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/banner_item.dart';
import '../../../models/category_item.dart';
import '../../../widgets/app_image.dart';

export '../../../models/banner_item.dart' show CategoryBannerItem;

class DepartmentCategoryGrid extends StatelessWidget {
  final List<CategoryBannerItem> banners;
  final ValueChanged<CategoryBannerItem>? onBannerTap;

  const DepartmentCategoryGrid({
    super.key,
    required this.banners,
    this.onBannerTap,
  });

  static const _bagImage =
      'https://images.unsplash.com/photo-1584917865442-de89df76afd3?w=800&auto=format&fit=crop&q=80';
  static const _images = {
    'cloth': 'assets/images/category/banner3.jpg',
    'shoe': 'assets/images/category/banner2.jpg',
    'accessor': _bagImage,
    'bag': _bagImage,
  };

  static CategoryBannerItem bannerFor(CategoryItem category) {
    final name = category.name.toLowerCase();
    return CategoryBannerItem(
      id: category.id,
      title: category.name,
      imagePath: category.image.isNotEmpty
          ? category.image
          : _images.entries
                    .where((e) => name.contains(e.key))
                    .firstOrNull
                    ?.value ??
                '',
      slug: category.slug,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (banners.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: banners.map((item) {
          return Padding(
            key: ValueKey('tile-${item.id}'),
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () {
                if (onBannerTap != null) {
                  onBannerTap!(item);
                }
              },
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                height: 145,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: AppImage(
                        imagePath: item.imagePath,
                        fallbackUrl: item.fallbackUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.70),
                          ],
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        item.title.toUpperCase(),
                        style: AppTypography.headingMedium.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
