import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/banner_item.dart';
import '../../../widgets/app_image.dart';

export '../../../models/banner_item.dart' show CategoryBannerItem;

class DepartmentCategoryGrid extends StatelessWidget {
  static const List<CategoryBannerItem> defaultBanners = [
    CategoryBannerItem(
      id: 'accessories',
      title: 'ACCESSORIES',
      imagePath: 'assets/images/category/banner1.jpg',
      slug: 'accessories',
    ),
    CategoryBannerItem(
      id: 'clothing',
      title: 'CLOTHING',
      imagePath: 'assets/images/category/banner3.jpg',
      slug: 'clothing',
    ),
    CategoryBannerItem(
      id: 'shoes',
      title: 'SHOES',
      imagePath: 'assets/images/category/banner2.jpg',
      slug: 'shoes',
    ),
  ];

  final List<CategoryBannerItem>? banners;
  final ValueChanged<CategoryBannerItem>? onBannerTap;

  const DepartmentCategoryGrid({super.key, this.banners, this.onBannerTap});

  @override
  Widget build(BuildContext context) {
    final list = banners ?? defaultBanners;
    if (list.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: list.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InkWell(
              onTap: () {
                if (onBannerTap != null) {
                  onBannerTap!(item);
                }
              },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                height: 145,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: AppImage(
                        imagePath: item.imagePath,
                        fallbackUrl: item.fallbackUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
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
                          fontWeight: FontWeight.w800,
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
