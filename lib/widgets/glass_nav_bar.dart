import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';
import 'atelier_glass_surface.dart';

/// Floating Liquid Glass capsule navigation bar for the main tabs.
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
    final activeIndex = currentIndex.clamp(0, items.length - 1);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Five labels share one row, so they stop growing before they collide.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            10,
          ),
          child: AtelierGlassSurface(
            height: 64,
            borderRadius: AppRadius.capsule,
            blurSigma: 24,
            opacity: 0.82,
            padding: const EdgeInsets.all(4),
            child: Material(
              type: MaterialType.transparency,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final slotWidth = constraints.maxWidth / items.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        left: slotWidth * activeIndex,
                        top: 0,
                        bottom: 0,
                        width: slotWidth,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.black.withValues(alpha: 0.90),
                              borderRadius: BorderRadius.circular(
                                AppRadius.sheet,
                              ),
                              border: Border.all(
                                color: AppColors.white.withValues(alpha: 0.14),
                                width: 0.75,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (index, (label, icon, activeIcon, count))
                              in items.indexed)
                            Expanded(
                              child: _navItem(
                                index: index,
                                label: label,
                                icon: index == activeIndex ? activeIcon : icon,
                                badgeCount: count,
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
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
    final color = isSelected ? AppColors.white : AppColors.textSecondary;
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
          borderRadius: BorderRadius.circular(AppRadius.sheet),
          onTap: () {
            HapticFeedback.selectionClick();
            if (isSelected && onReselect != null) {
              onReselect(index);
            } else {
              onTap(index);
            }
          },
          child: ExcludeSemantics(
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                          backgroundColor: isSelected
                              ? AppColors.white
                              : AppColors.saleRed,
                          textColor: isSelected
                              ? AppColors.black
                              : AppColors.white,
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
