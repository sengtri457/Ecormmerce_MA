import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';

class GlassFloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int bagBadgeCount;
  final int wishlistBadgeCount;

  const GlassFloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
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
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: AppSpacing.md,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.circular),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                height: 68,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(AppRadius.circular),
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.8),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 20,
                      spreadRadius: 1,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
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
    final color = isSelected ? AppColors.white : AppColors.black;
    final radius = BorderRadius.circular(20);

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
            onTap(index);
          },
          borderRadius: radius,
          child: ExcludeSemantics(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.activeNav : Colors.transparent,
                borderRadius: radius,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Badge.count(
                      count: badgeCount,
                      maxCount: 99,
                      isLabelVisible: badgeCount > 0,
                      backgroundColor: isSelected
                          ? AppColors.white
                          : AppColors.saleRed,
                      textColor: isSelected ? AppColors.black : AppColors.white,
                      child: Icon(icon, size: 22, color: color),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      style: AppTypography.badge.copyWith(
                        color: color,
                        letterSpacing: 0,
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
