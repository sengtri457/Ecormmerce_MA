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

  static const _icons = {
    'cloth': 'Clothes',
    'shoe': 'shoes',
    'boot': 'shoes',
    'bag': 'bag',
    'dress': 'dress',
    'jacket': 'jacket',
    'coat': 'coat',
    'cap': 'cap',
  };

  static CategoryPillItem itemFor(Subcategory subcategory) {
    final name = subcategory.name.toLowerCase();
    final asset = _icons.entries
        .where((e) => name.contains(e.key))
        .firstOrNull
        ?.value;
    final icon = subcategory.icon ?? '';
    return CategoryPillItem(
      id: subcategory.id,
      label: subcategory.name,
      icon: icon.isEmpty && asset != null
          ? 'assets/icons/category-horizental/$asset.png'
          : icon,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 106,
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
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: AppColors.borderLight,
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Center(
                        child: AppImage(
                          imagePath: item.icon,
                          width: 26,
                          height: 26,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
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
}
