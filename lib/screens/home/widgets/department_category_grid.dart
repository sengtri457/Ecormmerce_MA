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

  static const _tileHeight = 150.0;
  static const _gap = AppSpacing.md;

  @override
  Widget build(BuildContext context) {
    if (banners.isEmpty) return const SizedBox.shrink();

    // Three or more tiles open with one tall tile beside two short ones.
    final lead = banners.length >= 3 ? 3 : 0;
    final rest = banners.skip(lead).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        spacing: _gap,
        children: [
          if (lead > 0)
            SizedBox(
              height: _tileHeight * 2 + _gap,
              child: Row(
                spacing: _gap,
                children: [
                  Expanded(flex: 6, child: _tile(banners[0])),
                  Expanded(
                    flex: 5,
                    child: Column(
                      spacing: _gap,
                      children: [
                        Expanded(child: _tile(banners[1])),
                        Expanded(child: _tile(banners[2])),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          for (var i = 0; i < rest.length; i += 2)
            SizedBox(
              height: _tileHeight,
              child: Row(
                spacing: _gap,
                children: [
                  for (final item in rest.skip(i).take(2))
                    Expanded(child: _tile(item)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tile(CategoryBannerItem item) {
    return ClipRRect(
      key: ValueKey('tile-${item.id}'),
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AppImage(
            imagePath: item.imagePath,
            fallbackUrl: item.fallbackUrl,
            fit: BoxFit.cover,
          ),
          DecoratedBox(
            decoration: const BoxDecoration(gradient: AppColors.photoScrim),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onBannerTap?.call(item),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.displaySmall.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
