import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/di/app_scope.dart';
import '../../core/network/api_envelope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/wishlist_action_helper.dart';
import '../../models/product.dart';
import '../../models/recommendation_models.dart';
import '../../models/review_models.dart';
import '../../repositories/cart_repository.dart';
import '../../repositories/catalog_repository.dart';
import '../../repositories/review_repository.dart';
import '../../repositories/wishlist_repository.dart';
import '../auth/sign_in_screen.dart';
import '../bag/shopping_bag_screen.dart';
import '../wishlist/widgets/size_picker_bottom_sheet.dart';
import 'size_guide_sheet.dart';
import 'widgets/product_accordion_section.dart';
import 'widgets/product_bottom_bar.dart';
import 'widgets/product_color_selector.dart';
import 'widgets/product_gallery_carousel.dart';
import 'widgets/product_header_info.dart';
import 'widgets/product_recommendations.dart';
import 'widgets/product_reviews_section.dart';
import 'widgets/product_size_selector.dart';
import 'widgets/rate_product_bottom_sheet.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  final RecommendationSurface? sourceSurface;
  final int? sourceProductId;
  final RecommendationStrategy? sourceStrategy;

  /// Keeps the first color and size of [product] once the details load.
  final bool keepInitialSelection;

  /// Opens the review form once the page has loaded.
  final bool openReview;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.sourceSurface,
    this.sourceProductId,
    this.sourceStrategy,
    this.keepInitialSelection = false,
    this.openReview = false,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Product _product;
  late String _selectedColor;
  late String _selectedSize;
  int _quantity = 1;
  bool _hasUserSelection = false;
  bool _isLoadingDetail = false;
  bool _detailFailed = false;
  bool _isAddingToBag = false;

  bool _didInitRemote = false;
  bool _didRecordView = false;
  bool _isLoadingReviews = false;
  List<RecommendedProductItem> _similarItems = const [];
  List<ProductReview> _reviews = const [];
  ProductRatingSummary? _ratingSummary;
  CustomerProductReviewStatus? _myReviewStatus;
  bool _reviewsHasNext = false;
  int _reviewsNextPage = 0;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _hasUserSelection = widget.keepInitialSelection;
    _selectedColor = _product.colors.isNotEmpty
        ? _product.colors.first.name
        : 'Default';
    _selectedSize = _product.sizes.isNotEmpty ? _product.sizes.first : 'M';
    _selectFirstAvailableVariant();
  }

  void _selectFirstAvailableVariant() {
    final variant = _product.firstAvailableVariant;
    if (variant == null) return;
    _selectedColor = variant.colorName;
    _selectedSize = variant.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitRemote) return;
    _didInitRemote = true;

    final deps = AppScope.of(context);
    if (!_didRecordView) {
      _didRecordView = true;
      if (deps.canFetchRecommendations) {
        unawaited(deps.recommendationController.recordProductView(_product.id));
      } else {
        deps.recentViewsStore.record(_product.id);
      }
    }

    final shouldFetchRemote =
        deps.catalogRepository is! RemoteCatalogRepository ||
        deps.reviewRepository is! RemoteReviewRepository ||
        deps.storefrontController.hasLoaded ||
        deps.canFetchRecommendations ||
        widget.product.uuidId != null ||
        deps.config.hasSupabaseConfig;

    if (shouldFetchRemote) {
      _isLoadingReviews = true;
      _isLoadingDetail = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadProductDetailAndReviews();
      });
    }
  }

  Future<void> _loadProductDetailAndReviews() async {
    final deps = AppScope.of(context);
    if (!mounted) return;
    if (!_isLoadingReviews) {
      setState(() => _isLoadingReviews = true);
    }

    try {
      Object? detailError;
      final detailFuture = deps.catalogRepository
          .getProductById(_product.id)
          .catchError((Object e) {
            detailError = e;
            return _product;
          });
      final reviewsFuture = deps.reviewRepository
          .getProductReviews(_product.id, page: 0, size: 10)
          .then<PaginationResponse<ProductReview>?>((v) => v)
          .catchError((_) => null);
      final summaryFuture = deps.reviewRepository
          .getRatingSummary(_product.id)
          .then<ProductRatingSummary?>((v) => v)
          .catchError((_) => null);
      final similarFuture = deps.canFetchRecommendations
          ? deps.recommendationController
                .loadSimilarProducts(_product.id, limit: 6)
                .then<RecommendationFeed?>((v) => v)
                .catchError((_) => null)
          : Future<RecommendationFeed?>.value(null);
      final myStatusFuture = deps.authController.isLoggedIn
          ? deps.reviewRepository
                .getMyReviewStatus(_product.id)
                .then<CustomerProductReviewStatus?>((v) => v)
                .catchError((_) => null)
          : Future<CustomerProductReviewStatus?>.value(null);
      final wishlistCheckFuture =
          deps.authController.isLoggedIn &&
              (deps.wishlistRepository is! RemoteWishlistRepository ||
                  deps.config.hasSupabaseConfig)
          ? deps.wishlistController
                .checkProductStatus(_product.id)
                .catchError((_) => false)
          : Future<bool>.value(false);

      // Applied first so slow reviews do not hold the buy button.
      final detail = await detailFuture;
      if (!mounted) return;
      setState(() {
        final hadVariants = _product.hasVariants;
        _product = detail;
        _isLoadingDetail = false;
        _detailFailed = detailError != null;
        // A choice made while loading stands if the fetched product has it.
        final keepSelection =
            _hasUserSelection &&
            (hadVariants ||
                detail.findVariant(
                      colorName: _selectedColor,
                      size: _selectedSize,
                    ) !=
                    null);
        if (!keepSelection) _selectFirstAvailableVariant();
        _clampQuantityToVariantStock();
      });
      // Without variants there is nothing on the page that can be bought.
      if (detailError != null && !detail.hasVariants) {
        _showDetailError(detailError!);
      }

      final reviewsPage = await reviewsFuture;
      final summary = await summaryFuture;
      final similar = await similarFuture;
      final myStatus = await myStatusFuture;
      await wishlistCheckFuture;

      if (!mounted) return;
      final nextSimilarItems = similar != null
          ? similar.items
                .where((item) => item.product.id != _product.id)
                .take(6)
                .toList()
          : const <RecommendedProductItem>[];

      setState(() {
        if (reviewsPage != null) {
          _reviews = reviewsPage.payload;
          _reviewsHasNext = reviewsPage.hasNext;
          _reviewsNextPage = 1;
        }
        if (summary != null) {
          _ratingSummary = summary;
        }
        if (similar != null) {
          _similarItems = nextSimilarItems;
        }
        _myReviewStatus = myStatus;
      });

      // Not without a known review status, and not on top of something the
      // shopper opened in the meantime.
      if (widget.openReview &&
          myStatus != null &&
          (ModalRoute.of(context)?.isCurrent ?? false)) {
        unawaited(_openRateBottomSheet(_product));
      }

      if (deps.canFetchRecommendations && nextSimilarItems.isNotEmpty) {
        for (var i = 0; i < nextSimilarItems.length; i++) {
          unawaited(
            deps.recommendationController.trackImpression(
              surface: RecommendationSurface.productSimilar,
              item: nextSimilarItems[i],
              sourceProductId: _product.id,
              position: i,
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingReviews = false);
      }
    }
  }

  void _showDetailError(Object error) {
    final isGone = error is ApiException && error.statusCode == 404;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isGone
              ? 'This product is no longer available.'
              : 'Unable to load this product.',
        ),
        backgroundColor: AppColors.alertRed,
        persist: false,
        action: isGone
            ? null
            : SnackBarAction(
                label: 'RETRY',
                textColor: AppColors.white,
                onPressed: () {
                  if (!mounted || _isLoadingDetail) return;
                  setState(() => _isLoadingDetail = true);
                  _loadProductDetailAndReviews();
                },
              ),
      ),
    );
  }

  Future<void> _refreshReviews() async {
    final deps = AppScope.of(context);
    try {
      final reviewsPage = await deps.reviewRepository.getProductReviews(
        _product.id,
        page: 0,
        size: 10,
      );
      final summary = await deps.reviewRepository.getRatingSummary(_product.id);
      final myStatus = deps.authController.isLoggedIn
          ? await deps.reviewRepository.getMyReviewStatus(_product.id)
          : null;
      if (!mounted) return;
      setState(() {
        _reviews = reviewsPage.payload;
        _reviewsHasNext = reviewsPage.hasNext;
        _reviewsNextPage = 1;
        _ratingSummary = summary;
        _myReviewStatus = myStatus;
      });
    } catch (_) {}
  }

  Future<void> _loadMoreReviews() async {
    final deps = AppScope.of(context);
    if (!_reviewsHasNext) return;
    try {
      final nextPage = await deps.reviewRepository.getProductReviews(
        _product.id,
        page: _reviewsNextPage,
        size: 10,
      );
      if (!mounted) return;
      setState(() {
        _reviews = [..._reviews, ...nextPage.payload];
        _reviewsHasNext = nextPage.hasNext;
        _reviewsNextPage += 1;
      });
    } catch (_) {}
  }

  void _openSizeGuide() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SizeGuideSheet(),
    );
  }

  void _openSizePicker() async {
    // List data has no variants yet, so the sheet would offer made-up sizes.
    if (_isLoadingDetail) return;
    final result = await SizePickerBottomSheet.showForVariant(
      context,
      product: _product,
      initialSize: _selectedSize,
      initialColor: _selectedColor,
      confirmButtonText: 'SELECT SIZE',
    );
    if (result == null || !mounted) return;
    setState(() {
      _hasUserSelection = true;
      _selectedSize = result.size;
      // The sheet reports a placeholder color for colorless variants.
      _selectedColor = result.variant?.colorName.isEmpty ?? false
          ? ''
          : result.color;
      _clampQuantityToVariantStock();
    });
  }

  void _clampQuantityToVariantStock() {
    final variant = _product.findVariant(
      colorName: _selectedColor,
      size: _selectedSize,
    );
    if (variant != null && variant.stockQuantity > 0 && _quantity > variant.stockQuantity) {
      _quantity = variant.stockQuantity;
    }
  }

  Future<void> _openRateBottomSheet(Product currentProduct) async {
    final deps = AppScope.of(context);
    if (!deps.authController.isLoggedIn) {
      await _signInToReview();
      return;
    }
    final useBackendReviews =
        deps.reviewRepository is! RemoteReviewRepository ||
        deps.config.hasSupabaseConfig;

    final existingReview = _myReviewStatus?.review;
    if (useBackendReviews &&
        _myReviewStatus != null &&
        !_myReviewStatus!.eligibleToReview &&
        !_myReviewStatus!.hasReviewed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Only verified purchasers with a paid or delivered order can submit a review.',
          ),
          backgroundColor: AppColors.black,
        ),
      );
      return;
    }

    var deleted = false;
    final result = await RateProductBottomSheet.show(
      context,
      product: currentProduct,
      existingReview: existingReview,
      onSubmitReview: useBackendReviews
          ? (rating, title, comment) async {
              if (existingReview != null) {
                await deps.reviewRepository.updateReview(
                  currentProduct.id,
                  existingReview.id,
                  rating: rating,
                  title: title,
                  comment: comment,
                );
              } else {
                await deps.reviewRepository.createReview(
                  currentProduct.id,
                  rating: rating,
                  title: title,
                  comment: comment,
                );
              }
              await _refreshReviews();
            }
          : null,
      onDeleteReview: (useBackendReviews && existingReview != null)
          ? () async {
              await deps.reviewRepository.deleteReview(
                currentProduct.id,
                existingReview.id,
              );
              deleted = true;
              await _refreshReviews();
            }
          : null,
    );

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deleted
                ? 'Your review for ${currentProduct.title} has been deleted.'
                : existingReview != null
                ? 'Your review for ${currentProduct.title} has been updated.'
                : 'Thank you for rating ${currentProduct.title}!',
          ),
          backgroundColor: AppColors.black,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _signInToReview() async {
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const SignInScreen(returnOnSuccess: true),
      ),
    );
    if (signedIn == true && mounted) {
      await _refreshReviews();
    }
  }

  Future<void> _shareProduct(double effectivePrice) async {
    await Clipboard.setData(
      ClipboardData(
        text:
            '${_product.title} — ${_product.brand} (${effectivePrice.toCurrency()})',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Product details copied to clipboard.'),
        backgroundColor: AppColors.black,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _contactSupport() {
    final settings = AppScope.of(context).storefrontController.settings;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Customer Care',
          style: AppTypography.headingSmall.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Our client advisors are available Monday to Saturday, 9am - 8pm.\n\n'
          'Email: ${settings.supportEmail}\n'
          'Tel: ${settings.supportPhone}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'CLOSE',
              style: TextStyle(color: AppColors.black),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleAddToCart(
    Product currentProduct,
    ProductVariant? variant,
  ) async {
    if (variant != null && !variant.inStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected color and size is currently out of stock.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    final deps = AppScope.of(context);
    final useBackendCart =
        deps.cartRepository is! RemoteCartRepository ||
        deps.config.hasSupabaseConfig;

    if (!useBackendCart) {
      if (!deps.authController.isLoggedIn) {
        final signedIn = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) => const SignInScreen(returnOnSuccess: true),
          ),
        );
        if (signedIn != true || !mounted) return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to add item to bag without a backend session.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    if (variant == null || variant.id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selected variant is unavailable.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    if (!deps.authController.isLoggedIn) {
      final signedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const SignInScreen(returnOnSuccess: true),
        ),
      );
      if (signedIn != true || !mounted) return;
    }

    if (_isAddingToBag) return;
    HapticFeedback.lightImpact();
    final quantity = _quantity;
    setState(() => _isAddingToBag = true);
    final bool ok;
    try {
      ok = await deps.cartController.addItem(
        variantId: variant.id,
        quantity: quantity,
      );
    } finally {
      if (mounted) setState(() => _isAddingToBag = false);
    }
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deps.cartController.errorMessage ?? 'Unable to add item to bag.',
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    if (widget.sourceSurface != null && deps.canFetchRecommendations) {
      unawaited(
        deps.recommendationController.trackAddToBag(
          surface: widget.sourceSurface!,
          productId: currentProduct.id,
          sourceProductId: widget.sourceProductId,
          strategy: widget.sourceStrategy ?? RecommendationStrategy.hybrid,
        ),
      );
    }
    final options = [
      variant.colorName,
      variant.size,
    ].where((s) => s.isNotEmpty).join(', ');
    final label = options.isEmpty ? '' : ' ($options)';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added $quantity x ${currentProduct.title}$label to bag.',
        ),
        backgroundColor: AppColors.black,
        behavior: SnackBarBehavior.floating,
        persist: false,
        action: SnackBarAction(
          label: 'VIEW BAG',
          textColor: AppColors.white,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ShoppingBagScreen()),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);

    final recommendedProducts = _similarItems
        .map((item) => item.product)
        .toList(growable: false);

    final List<String> images = _product.images.isNotEmpty
        ? _product.images
        : const [''];

    final bool isOneSize =
        _product.sizes.length == 1 &&
        _product.sizes.first.toLowerCase() == 'one size';

    final unavailableSizes = {
      if (_product.hasVariants)
        for (final size in _product.sizes)
          if (!(_product
                  .findVariant(colorName: _selectedColor, size: size)
                  ?.inStock ??
              false))
            size,
    };

    final selectedVariant = _product.findVariant(
      colorName: _selectedColor,
      size: _selectedSize,
    );
    final effectivePrice = _product.effectivePriceFor(selectedVariant);
    final isOutOfStock = selectedVariant != null && !selectedVariant.inStock;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.chevron_left,
            size: 28,
            color: AppColors.black,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _product.title.toUpperCase(),
          style: AppTypography.headingSmall.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
            color: AppColors.black,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.ios_share, size: 20, color: AppColors.black),
            tooltip: 'Share',
            onPressed: () => _shareProduct(effectivePrice),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  ProductGalleryCarousel(
                    product: _product,
                    images: images,
                  ),
                  ProductHeaderInfo(
                    product: _product,
                    displayPriceOverride: effectivePrice,
                    ratingOverride: _ratingSummary?.averageRating,
                    reviewCountOverride: _ratingSummary?.reviewCount,
                    selectedVariant: selectedVariant,
                    onRateTap: () => _openRateBottomSheet(_product),
                  ),
                  ProductColorSelector(
                    colors: _product.colors,
                    selectedColor: _selectedColor,
                    onColorSelected: (col) => setState(() {
                      _hasUserSelection = true;
                      _selectedColor = col;
                      _clampQuantityToVariantStock();
                    }),
                  ),
                  ProductSizeSelector(
                    sizes: _product.sizes,
                    unavailableSizes: unavailableSizes,
                    selectedSize: _selectedSize,
                    isOneSize: isOneSize,
                    isLoading: _isLoadingDetail,
                    onSizeSelected: (size) => setState(() {
                      _hasUserSelection = true;
                      _selectedSize = size;
                      _clampQuantityToVariantStock();
                    }),
                    onOpenSizeGuide: _openSizeGuide,
                  ),
                  ProductAccordionSection(
                    product: _product,
                    settings: AppScope.of(context).storefrontController.settings,
                    onOpenSizeGuide: _openSizeGuide,
                    onContactSupport: _contactSupport,
                  ),
                  ListenableBuilder(
                    listenable: deps.authController,
                    builder: (context, _) {
                      return ProductReviewsSection(
                        summary: _ratingSummary,
                        reviews: _reviews,
                        myReviewStatus: _myReviewStatus,
                        isLoggedIn: deps.authController.isLoggedIn,
                        isLoading: _isLoadingReviews,
                        hasNext: _reviewsHasNext,
                        onWriteOrEditReview: () =>
                            _openRateBottomSheet(_product),
                        onSignInToReview: _signInToReview,
                        onLoadMore: _loadMoreReviews,
                      );
                    },
                  ),
                  ListenableBuilder(
                    listenable: Listenable.merge([
                      deps.authController,
                      deps.wishlistController,
                    ]),
                    builder: (context, _) {
                      return ProductRecommendations(
                        currentProduct: _product,
                        recommendedProducts: recommendedProducts,
                        recommendedItems: _similarItems,
                        favoriteIds: deps.wishlistController.productIds,
                        onToggleFavorite: (rec) =>
                            WishlistActionHelper.toggleFavorite(context, rec),
                        onItemTap: (item, index) {
                          if (deps.canFetchRecommendations) {
                            unawaited(
                              deps.recommendationController.trackClick(
                                surface: RecommendationSurface.productSimilar,
                                item: item,
                                sourceProductId: _product.id,
                                position: index,
                              ),
                            );
                          }
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProductDetailScreen(
                                product: item.product,
                                sourceSurface:
                                    RecommendationSurface.productSimilar,
                                sourceProductId: _product.id,
                                sourceStrategy: item.strategy,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          ProductBottomBar(
            quantity: _quantity,
            selectedSize: _selectedSize,
            isOneSize: isOneSize,
            isOutOfStock: isOutOfStock,
            isLoading: _isLoadingDetail || _isAddingToBag,
            isUnavailable:
                (_product.hasVariants || _detailFailed) &&
                selectedVariant == null,
            maxQuantity: selectedVariant != null && selectedVariant.stockQuantity > 0
                ? selectedVariant.stockQuantity
                : null,
            onOpenSizePicker: _openSizePicker,
            onIncrement: () {
              final maxStock = selectedVariant?.stockQuantity;
              if (maxStock != null && _quantity >= maxStock) return;
              setState(() => _quantity++);
            },
            onDecrement: () {
              if (_quantity > 1) setState(() => _quantity--);
            },
            onAddToBag: () => _handleAddToCart(_product, selectedVariant),
          ),
        ],
      ),
    );
  }
}
