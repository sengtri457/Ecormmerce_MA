import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/category_pill_item.dart';
import '../../../models/subcategory.dart';
import '../../../widgets/app_image.dart';

export '../../../models/category_pill_item.dart';

class CategoryHorizontalList extends StatelessWidget {
  final List<CategoryPillItem> items;
  final ValueChanged<CategoryPillItem> onItemTap;

  const CategoryHorizontalList({
    super.key,
    required this.items,
    required this.onItemTap,
  });

  static CategoryPillItem itemFor(Subcategory subcategory) => CategoryPillItem(
    id: subcategory.id,
    label: subcategory.name,
    icon: subcategory.icon ?? '',
  );

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      // Room for a 64px photo and one line of text at any text size.
      height: 82 + MediaQuery.textScalerOf(context).scale(17),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = items[index];

          return SizedBox(
            width: 72,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onItemTap(item),
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    ClipOval(
                      child: Container(
                        width: 64,
                        height: 64,
                        color: AppColors.surfaceSubtle,
                        alignment: Alignment.center,
                        child: item.icon.isEmpty
                            ? _monogram(item.label)
                            : AppImage(
                                imagePath: item.icon,
                                width: 64,
                                height: 64,
                                errorWidget: _monogram(item.label),
                              ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _monogram(String label) => ExcludeSemantics(
    child: Text(
      label.characters.firstOrNull?.toUpperCase() ?? '',
      textScaler: TextScaler.noScaling,
      style: AppTypography.displayMedium,
    ),
  );
}
