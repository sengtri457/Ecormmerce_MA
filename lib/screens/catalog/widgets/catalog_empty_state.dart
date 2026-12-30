import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_typography.dart';
import '../../../widgets/app_button.dart';

class CatalogEmptyState extends StatelessWidget {
  /// Null when there is nothing to reset, which hides the button.
  final VoidCallback? onResetFilters;

  const CatalogEmptyState({super.key, this.onResetFilters});

  @override
  Widget build(BuildContext context) {
    final canReset = onResetFilters != null;
    // Scrolls so it can be pulled to refresh and fits above the keyboard.
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.search_off,
                  size: 48,
                  color: AppColors.placeholder,
                ),
                const SizedBox(height: 12),
                Text(
                  canReset
                      ? 'No products match your filter'
                      : 'No products yet',
                  textAlign: TextAlign.center,
                  style: AppTypography.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  canReset
                      ? 'Try resetting filters or adjusting search term.'
                      : 'Please check back soon.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall,
                ),
                if (canReset) ...[
                  const SizedBox(height: 20),
                  AppButton.outlined(
                    text: 'Reset filters',
                    width: 200,
                    onPressed: onResetFilters,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
