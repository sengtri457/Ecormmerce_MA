import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_typography.dart';

/// The bar docked at the bottom of the main tabs.
class GlassFloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Called instead of [onTap] when the open tab is tapped again.
  final ValueChanged<int>? onReselect;
  final int bagBadgeCount;
  final int wishlistBadgeCount;

  const GlassFloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.onReselect,
    this.bagBadgeCount = 0,
    this.wishlistBadgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    // Same order as the screens in MainNavScreen.
    final items = [
      ('Home', Icons.home_outlined, Icons.home, 0),
      ('Category', Icons.grid_view_outlined, Icons.grid_view_rounded, 0),
      ('Wishlist', Icons.favorite_border, Icons.favorite, wishlistBadgeCount),
      ('Bag', Icons.shopping_bag_outlined, Icons.shopping_bag, bagBadgeCount),
      ('Account', Icons.person_outline, Icons.person, 0),
    ];

    // Five labels share one row, so they stop growing before they collide.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.background,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 58,
            child: Row(
              children: [
                for (final (index, (label, icon, activeIcon, count))
                    in items.indexed)
                  Expanded(
                    child: _navItem(
                      index: index,
                      label: label,
                      icon: index == currentIndex ? activeIcon : icon,
                      badgeCount: count,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem({
    required int index,
    required String label,
    required IconData icon,
    required int badgeCount,
  }) {
    final isSelected = currentIndex == index;
    final color = isSelected ? AppColors.black : AppColors.textMuted;
    final onReselect = this.onReselect;

    return Semantics(
      container: true,
      label: badgeCount > 0 ? '$label, $badgeCount' : label,
      button: true,
      selected: isSelected,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            if (isSelected && onReselect != null) {
              onReselect(index);
            } else {
              onTap(index);
            }
          },
          child: ExcludeSemantics(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Badge.count(
                      count: badgeCount,
                      maxCount: 99,
                      isLabelVisible: badgeCount > 0,
                      backgroundColor: AppColors.saleRed,
                      textColor: AppColors.white,
                      child: Icon(icon, size: 22, color: color),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      style: AppTypography.badge.copyWith(
                        color: color,
                        letterSpacing: 0,
                        fontWeight: isSelected ? FontWeight.w700 : null,
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? AppColors.activeNav
                            : AppColors.activeNav.withValues(alpha: 0),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
