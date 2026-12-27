import 'dart:ui';

import 'package:flutter/material.dart';
import '../../../core/di/app_scope.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/wishlist_action_helper.dart';
import '../../../models/product.dart';
import '../../../widgets/app_image.dart';

class ProductGalleryCarousel extends StatefulWidget {
  final Product product;
  final List<String> images;

  const ProductGalleryCarousel({
    super.key,
    required this.product,
    required this.images,
  });

  @override
  State<ProductGalleryCarousel> createState() => _ProductGalleryCarouselState();
}

class _ProductGalleryCarouselState extends State<ProductGalleryCarousel> {
  int _index = 0;

  void _openZoom(String image) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _GalleryZoomScreen(image: image),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final product = widget.product;
    final images = widget.images;

    return SizedBox(
      height: 360,
      child: Stack(
        children: [
          // Lets a mouse swipe on web, where only touch drags by default.
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
            child: PageView.builder(
              itemCount: images.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: Semantics(
                    button: images[index].isNotEmpty,
                    label: 'Photo ${index + 1} of ${images.length}',
                    child: GestureDetector(
                      onTap: images[index].isEmpty
                          ? null
                          : () => _openZoom(images[index]),
                      child: Container(
                        color: AppColors.surfaceSubtle,
                        width: double.infinity,
                        height: double.infinity,
                        child: AppImage(imagePath: images[index]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 14,
            left: AppSpacing.lg + 14,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.discountPercent > 0)
                    _buildBadge(
                      '-${product.discountPercent}%',
                      AppColors.alertRed,
                    ),
                  if (product.isNew) _buildBadge('NEW IN', AppColors.black),
                ],
              ),
            ),
          ),
          Positioned(
            top: 10,
            right: AppSpacing.lg + 10,
            child: ListenableBuilder(
              listenable: Listenable.merge([
                deps.authController,
                deps.wishlistController,
              ]),
              builder: (context, _) {
                final isFav = deps.wishlistController.isFavorite(product.id);
                return IconButton(
                  tooltip: isFav ? 'Remove from wishlist' : 'Add to wishlist',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.white.withValues(alpha: 0.9),
                    minimumSize: const Size.square(44),
                  ),
                  onPressed: () =>
                      WishlistActionHelper.toggleFavorite(context, product),
                  icon: Icon(
                    isFav ? Icons.favorite : Icons.favorite_border,
                    size: 20,
                    color: isFav ? AppColors.alertRed : AppColors.black,
                  ),
                );
              },
            ),
          ),
          if (images.length > 1)
            Positioned(
              bottom: 14,
              right: AppSpacing.lg + 14,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(AppRadius.circular),
                  ),
                  child: Text(
                    // The list can shrink when the details load.
                    '${_index.clamp(0, images.length - 1) + 1} / ${images.length}',
                    style: AppTypography.badge.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        text,
        style: AppTypography.badge.copyWith(
          color: AppColors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _GalleryZoomScreen extends StatelessWidget {
  final String image;

  const _GalleryZoomScreen({required this.image});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 4,
              child: AppImage(imagePath: image, fit: BoxFit.contain),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, color: AppColors.white),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.black.withValues(alpha: 0.5),
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
