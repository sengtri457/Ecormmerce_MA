import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/product.dart';
import '../../../widgets/app_image.dart';

class ProductGalleryCarousel extends StatefulWidget {
  final Product product;
  final List<String> images;

  /// Matches the photo the shopper tapped, so it flies into place.
  final String? heroTag;

  const ProductGalleryCarousel({
    super.key,
    required this.product,
    required this.images,
    this.heroTag,
  });

  /// A 4:5 photo that still leaves room for the title on short screens.
  static double heightFor(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return math.min(size.width * 5 / 4, size.height * 0.62);
  }

  @override
  State<ProductGalleryCarousel> createState() => _ProductGalleryCarouselState();
}

class _ProductGalleryCarouselState extends State<ProductGalleryCarousel> {
  int _index = 0;

  void _openZoom(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            _GalleryZoomScreen(images: widget.images, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final images = widget.images;
    final heroTag = widget.heroTag;

    return SizedBox(
      height: ProductGalleryCarousel.heightFor(context),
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
              itemBuilder: (context, index) {
                final photo = ColoredBox(
                  color: AppColors.surfaceSubtle,
                  child: AppImage(
                    imagePath: images[index],
                    width: double.infinity,
                    height: double.infinity,
                  ),
                );
                return Semantics(
                  button: images[index].isNotEmpty,
                  label: 'Photo ${index + 1} of ${images.length}',
                  child: GestureDetector(
                    onTap: images[index].isEmpty
                        ? null
                        : () => _openZoom(index),
                    child: index == 0 && heroTag != null
                        ? Hero(tag: heroTag, child: photo)
                        : photo,
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: AppSpacing.md,
            left: AppSpacing.lg,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.discountPercent > 0)
                    _buildBadge(
                      '-${product.discountPercent}%',
                      AppColors.saleRed,
                    ),
                  if (product.isNew) _buildBadge('NEW', AppColors.black),
                ],
              ),
            ),
          ),
          if (images.length > 1)
            Positioned(
              bottom: AppSpacing.lg,
              right: AppSpacing.lg,
              // The list can shrink when the details load.
              child: _PhotoCounter(
                index: _index.clamp(0, images.length - 1),
                count: images.length,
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

class _GalleryZoomScreen extends StatefulWidget {
  final List<String> images;
  final int initialIndex;

  const _GalleryZoomScreen({required this.images, required this.initialIndex});

  @override
  State<_GalleryZoomScreen> createState() => _GalleryZoomScreenState();
}

class _GalleryZoomScreenState extends State<_GalleryZoomScreen> {
  late final _pageController = PageController(initialPage: widget.initialIndex);
  final _zoomController = TransformationController();
  late int _index = widget.initialIndex;
  bool _isZoomed = false;

  @override
  void dispose() {
    _pageController.dispose();
    _zoomController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.black,
      body: Stack(
        children: [
          ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
            child: PageView.builder(
              controller: _pageController,
              // A drag moves the photo while it is zoomed in, not the page.
              physics: _isZoomed ? const NeverScrollableScrollPhysics() : null,
              itemCount: widget.images.length,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) => InteractiveViewer(
                transformationController: _zoomController,
                maxScale: 4,
                onInteractionEnd: (_) => setState(
                  () => _isZoomed =
                      _zoomController.value.getMaxScaleOnAxis() > 1.01,
                ),
                child: Semantics(
                  image: true,
                  label: 'Photo ${index + 1} of ${widget.images.length}',
                  child: AppImage(
                    imagePath: widget.images[index],
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Stack(
              children: [
                Align(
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
                if (widget.images.length > 1)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: _PhotoCounter(
                        index: _index,
                        count: widget.images.length,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoCounter extends StatelessWidget {
  final int index;
  final int count;

  const _PhotoCounter({required this.index, required this.count});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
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
          '${index + 1} / $count',
          style: AppTypography.badge.copyWith(color: AppColors.white),
        ),
      ),
    );
  }
}
