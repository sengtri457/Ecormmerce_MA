import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/department_content.dart';
import '../../../widgets/app_image.dart';
import '../../../widgets/atelier_glass_surface.dart';

class HomeHeroCarousel extends StatelessWidget {
  final PageController controller;
  final List<HeroBannerSlide> slides;
  final int currentIndex;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<HeroBannerSlide> onSlideTap;

  const HomeHeroCarousel({
    super.key,
    required this.controller,
    required this.slides,
    required this.currentIndex,
    required this.onPageChanged,
    required this.onSlideTap,
  });

  /// Close to a 4:5 photo on phones. Grows with the text size so the copy
  /// always fits.
  static double heightFor(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return (MediaQuery.sizeOf(context).width * 1.05).clamp(320, 520) +
        110 * math.max(0, textScale - 1);
  }

  @override
  Widget build(BuildContext context) {
    if (slides.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: heightFor(context),
      child: Stack(
        children: [
          PageView.builder(
            controller: controller,
            itemCount: slides.length,
            onPageChanged: onPageChanged,
            itemBuilder: (context, index) {
              final slide = slides[index];
              return InkWell(
                onTap: slide.cta.isEmpty ? null : () => onSlideTap(slide),
                child: _buildPhotoSlide(slide),
              );
            },
          ),
          if (slides.length > 1)
            Positioned(
              bottom: AppSpacing.xl,
              right: AppSpacing.lg,
              child: IgnorePointer(
                child: AtelierGlassSurface.lightweight(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    spacing: AppSpacing.xs,
                    children: List.generate(slides.length, (idx) {
                      final isActive = currentIndex == idx;
                      return AnimatedContainer(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        width: isActive ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.black
                              : AppColors.placeholder,
                          borderRadius: BorderRadius.circular(
                            AppRadius.circular,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPhotoSlide(HeroBannerSlide slide) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _buildPhoto(slide),
        DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.photoScrim),
          child: Padding(
            // Clear of the slide indicators.
            padding: const EdgeInsets.only(right: 56),
            child: _buildCopy(slide),
          ),
        ),
      ],
    );
  }

  Widget _buildPhoto(HeroBannerSlide slide) => AppImage(
    imagePath: slide.image,
    fallbackUrl: slide.fallback,
    fit: BoxFit.cover,
    height: double.infinity,
    errorWidget: const ColoredBox(
      color: AppColors.black,
      child: SizedBox.expand(),
    ),
  );

  Widget _buildCopy(HeroBannerSlide slide) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            slide.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.displayLarge.copyWith(color: AppColors.white),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            slide.subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyMedium.copyWith(color: AppColors.white),
          ),
          // The whole slide is the button. This names where it leads.
          if (slide.cta.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            AtelierGlassSurface.lightweight(
              borderRadius: AppRadius.capsule,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.md,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  slide.cta,
                  maxLines: 1,
                  style: AppTypography.button.copyWith(color: AppColors.black),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
