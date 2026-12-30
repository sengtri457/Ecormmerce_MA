import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../widgets/min_tap_area.dart';

class CatalogToolbar extends StatelessWidget {
  final int itemCount;
  final bool isGridView;
  final VoidCallback onToggleView;
  final VoidCallback onOpenFilter;
  final int activeFilterCount;

  const CatalogToolbar({
    super.key,
    required this.itemCount,
    required this.isGridView,
    required this.onToggleView,
    required this.onOpenFilter,
    this.activeFilterCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.formLabel.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            children: [
              IconButton(
                style: IconButton.styleFrom(minimumSize: const Size.square(44)),
                tooltip: isGridView ? 'List view' : 'Grid view',
                icon: Icon(
                  isGridView ? Icons.view_agenda_outlined : Icons.grid_view,
                  size: 20,
                  color: AppColors.black,
                ),
                onPressed: onToggleView,
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: onOpenFilter,
                child: MinTapArea(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.tune,
                          size: 16,
                          color: AppColors.black,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          activeFilterCount > 0
                              ? 'Filter ($activeFilterCount)'
                              : 'Filter',
                          style: AppTypography.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
