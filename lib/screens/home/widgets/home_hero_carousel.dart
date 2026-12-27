import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/department_content.dart';
import '../../../widgets/app_image.dart';

class HomeHeroCarousel extends StatelessWidget {
  final PageController controller;
  final List<HeroBannerSlide> slides;
  final int currentIndex;
  final Color promoColor;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<HeroBannerSlide> onSlideTap;

  const HomeHeroCarousel({
    super.key,
    required this.controller,
    required this.slides,
    required this.currentIndex,
    required this.promoColor,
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
                onTap: () => onSlideTap(slide),
                child: slide.isRedSplit
                    ? _buildSplitSlide(slide)
                    : _buildPhotoSlide(slide),
              );
            },
          ),
          Positioned(
            bottom: 20,
            right: AppSpacing.lg,
            child: Row(
              children: List.generate(slides.length, (idx) {
                final isActive = currentIndex == idx;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.only(left: AppSpacing.xs),
                  width: isActive ? 24 : 10,
                  height: 2,
                  color: isActive
                      ? AppColors.white
                      : AppColors.white.withValues(alpha: 0.55),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSplitSlide(HeroBannerSlide slide) {
    return ColoredBox(
      color: promoColor,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 11, child: _buildCopy(slide)),
          Expanded(flex: 10, child: _buildPhoto(slide)),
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
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          const SizedBox(height: AppSpacing.lg),
          // The whole slide is the button. This names where it leads.
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                slide.cta,
                maxLines: 1,
                style: AppTypography.button.copyWith(
                  color: AppColors.black,
                  fontSize: 11,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
