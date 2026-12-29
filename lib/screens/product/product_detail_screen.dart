import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/di/app_scope.dart';
import '../../core/network/api_envelope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/product.dart';
import '../../models/recommendation_models.dart';
import '../../models/review_models.dart';
import '../../repositories/cart_repository.dart';
import '../../repositories/catalog_repository.dart';
import '../../repositories/review_repository.dart';
import '../../repositories/wishlist_repository.dart';
import '../../widgets/atelier_glass_surface.dart';
import '../../widgets/product_card.dart';
import '../../widgets/wishlist_heart_button.dart';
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

  /// The tag of the list photo that opened this page.
  final String? heroTag;

  const ProductDetailScreen({
    super.key,
    required this.product,
    this.sourceSurface,
    this.sourceProductId,
    this.sourceStrategy,
    this.keepInitialSelection = false,
    this.openReview = false,
    this.heroTag,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Product _product;
  late String _selectedColor;

  /// Null until the shopper picks one of several sizes.
  String? _selectedSize;
  final ScrollController _scrollController = ScrollController();
  Timer? _addedTimer;
  bool _justAdded = false;
  bool _hasUserSelection = false;
  bool _isLoadingDetail = false;
  bool _detailFailed = false;
  bool _isAddingToBag = false;

  bool _didInitRemote = false;
  bool _didRecordView = false;
  bool _isLoadingReviews = false;
  bool _reviewsFailed = false;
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
    _selectDefaults();
  }

  void _selectDefaults() {
    final variant = _product.firstAvailableVariant;
    _selectedColor =
        variant?.colorName ?? _product.colors.firstOrNull?.name ?? 'Default';
    _selectedSize = _product.sizes.length > 1
        ? null
        : variant?.size ?? _product.sizes.firstOrNull ?? '';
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
                      size: _selectedSize ?? '',
                    ) !=
                    null);
        if (!keepSelection) _selectDefaults();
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
        _reviewsFailed = reviewsPage == null;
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
        _reviewsFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _reviewsFailed = true);
    }
  }

  Future<void> _retryReviews() async {
    setState(() => _isLoadingReviews = true);
    await _refreshReviews();
    if (mounted) setState(() => _isLoadingReviews = false);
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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to load more reviews. Please try again.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }
  }

  void _openSizeGuide() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SizeGuideSheet(),
    );
  }

  Future<void> _openSizePicker({bool addToBag = false}) async {
    // List data has no variants yet, so the sheet would offer made-up sizes.
    if (_isLoadingDetail) return;
    final result = await SizePickerBottomSheet.showForVariant(
      context,
      product: _product,
      initialSize: _selectedSize,
      initialColor: _selectedColor,
      requireInStock: addToBag,
      confirmButtonText: addToBag ? 'ADD TO BAG' : 'SELECT SIZE',
    );
    if (result == null || !mounted) return;
    setState(() {
      _hasUserSelection = true;
      _selectedSize = result.size;
      // The sheet reports a placeholder color for colorless variants.
      _selectedColor = result.variant?.colorName.isEmpty ?? false
          ? ''
          : result.color;
    });
    if (addToBag) await _handleAddToCart(_product, result.variant);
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
            fontWeight: FontWeight.w700,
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
    setState(() => _isAddingToBag = true);
    final bool ok;
    try {
      ok = await deps.cartController.addItem(
        variantId: variant.id,
        quantity: 1,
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

    setState(() => _justAdded = true);
    _addedTimer?.cancel();
    _addedTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _justAdded = false);
    });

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
        content: Text('Added ${currentProduct.title}$label to bag.'),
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
  void dispose() {
    _addedTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _roundButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) => AtelierGlassSurface(
    // The glass rim takes 2, which leaves a 44 button.
    width: 46,
    height: 46,
    borderRadius: AppRadius.circular,
    blurSigma: 16,
    child: IconButton(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      icon: Icon(icon, size: 20, color: AppColors.black),
      onPressed: onPressed,
    ),
  );

  /// The photos sit behind the bar until the page scrolls past them. Then the
  /// bar shows the title.
  Widget _buildGalleryAppBar(List<String> images, double price) {
    final expandedHeight =
        ProductGalleryCarousel.heightFor(context) -
        MediaQuery.paddingOf(context).top;

    return ListenableBuilder(
      listenable: _scrollController,
      builder: (context, _) {
        final isCollapsed =
            _scrollController.hasClients &&
            _scrollController.offset > expandedHeight - kToolbarHeight * 1.5;

        return SliverAppBar(
          pinned: true,
          centerTitle: true,
          expandedHeight: expandedHeight,
          backgroundColor: AppColors.background,
          shape: isCollapsed
              ? const Border(bottom: BorderSide(color: AppColors.border))
              : null,
          leadingWidth: 60,
          leading: Center(
            child: _roundButton(
              icon: Icons.arrow_back_ios_new,
              tooltip: 'Back',
              onPressed: () => Navigator.pop(context),
            ),
          ),
          title: isCollapsed
              ? Text(
                  _product.title,
                  style: AppTypography.headingMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : null,
          actions: [
            _roundButton(
              icon: Icons.ios_share,
              tooltip: 'Share',
              onPressed: () => _shareProduct(price),
            ),
            const SizedBox(width: AppSpacing.sm),
            WishlistHeartButton(
              product: _product,
              discSize: 46,
              iconSize: 20,
              useBlur: true,
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.pin,
            background: ProductGalleryCarousel(
              product: _product,
              images: images,
              heroTag: widget.heroTag,
            ),
          ),
        );
      },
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

    final selectedSize = _selectedSize;
    final needsSize = _product.hasVariants && selectedSize == null;
    final selectedVariant = selectedSize == null
        ? null
        : _product.findVariant(colorName: _selectedColor, size: selectedSize);
    final effectivePrice = _product.effectivePriceFor(
      needsSize ? _product.firstAvailableVariant : selectedVariant,
    );
    final isOutOfStock = needsSize
        ? unavailableSizes.length == _product.sizes.length
        : selectedVariant != null && !selectedVariant.inStock;

    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: ProductBottomBar(
        selectedSize: selectedSize,
        isOneSize: isOneSize,
        isOutOfStock: isOutOfStock,
        isLoading: _isLoadingDetail || _isAddingToBag,
        isSuccess: _justAdded,
        unitPrice: effectivePrice,
        isUnavailable:
            !needsSize &&
            (_product.hasVariants || _detailFailed) &&
            selectedVariant == null,
        onOpenSizePicker: _openSizePicker,
        onAddToBag: needsSize
            ? () => _openSizePicker(addToBag: true)
            : () => _handleAddToCart(_product, selectedVariant),
      ),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          _buildGalleryAppBar(images, effectivePrice),
          SliverPadding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    }),
                  ),
                  ProductSizeSelector(
                    sizes: _product.sizes,
                    unavailableSizes: unavailableSizes,
                    selectedSize: selectedSize ?? '',
                    isOneSize: isOneSize,
                    isLoading: _isLoadingDetail,
                    onSizeSelected: (size) => setState(() {
                      _hasUserSelection = true;
                      _selectedSize = size;
                    }),
                    onOpenSizeGuide: _openSizeGuide,
                  ),
                  ProductAccordionSection(
                    product: _product,
                    settings: AppScope.of(
                      context,
                    ).storefrontController.settings,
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
                        onRetry: _reviewsFailed ? _retryReviews : null,
                      );
                    },
                  ),
                  ProductRecommendations(
                    currentProduct: _product,
                    recommendedProducts: recommendedProducts,
                    recommendedItems: _similarItems,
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
                            heroTag: ProductCard.heroTagFor(
                              ProductRecommendations.heroScopeFor(_product),
                              item.product,
                            ),
                            sourceSurface: RecommendationSurface.productSimilar,
                            sourceProductId: _product.id,
                            sourceStrategy: item.strategy,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
