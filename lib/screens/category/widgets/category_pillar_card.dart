import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/category_item.dart';
import '../../../widgets/app_image.dart';
import '../../../widgets/min_tap_area.dart';

class CategoryPillarCard extends StatelessWidget {
  final CategoryItem category;
  final VoidCallback onTap;
  final void Function(String subcategoryName) onSubcategoryTap;

  const CategoryPillarCard({
    super.key,
    required this.category,
    required this.onTap,
    required this.onSubcategoryTap,
  });

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onTap,
            child: SizedBox(
              // Room for a two-line title at larger text sizes.
              height: 140 + 100 * math.max(0, textScale - 1),
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AppImage(imagePath: category.image, fit: BoxFit.cover),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: AppColors.photoScrim,
                    ),
                  ),
                  Positioned(
                    left: 16,
                    bottom: 14,
                    right: 16,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headingLarge.copyWith(
                                color: AppColors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.0,
                              ),
                            ),
                            if (category.itemCount > 0) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${category.itemCount} ${category.itemCount == 1 ? 'ITEM' : 'ITEMS'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.badge.copyWith(
                                  color: AppColors.white.withValues(
                                    alpha: 0.85,
                                  ),
                                  fontSize: 10,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.white.withValues(alpha: 0.5),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'VIEW ALL',
                                style: AppTypography.badge.copyWith(
                                  color: AppColors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_forward_ios,
                                size: 9,
                                color: AppColors.white,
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
          ),
          Padding(
            // The touch areas already leave space above and below the buttons.
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: category.subcategories.map((sub) {
                final subName = sub.name;
                final isAll = subName.startsWith('All');
                return Semantics(
                  button: true,
                  child: InkWell(
                    onTap: () => onSubcategoryTap(subName),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: MinTapArea(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isAll ? AppColors.black : AppColors.white,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          border: Border.all(
                            color: isAll ? AppColors.black : AppColors.border,
                          ),
                        ),
                        child: Text(
                          subName,
                          style: AppTypography.bodySmall.copyWith(
                            fontWeight: isAll
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isAll
                                ? AppColors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
