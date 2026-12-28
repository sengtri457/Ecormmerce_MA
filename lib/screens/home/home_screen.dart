import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../controllers/storefront_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/department_content.dart';
import '../../models/department_taxonomy.dart';
import '../../models/product.dart';
import '../../models/recommendation_models.dart';
import '../../services/department_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/atelier_wordmark.dart';
import '../../widgets/product_card.dart';
import '../../widgets/trust_badges.dart';
import '../catalog/product_list_screen.dart';
import '../product/product_detail_screen.dart';
import 'widgets/category_horizontal_list.dart';
import 'widgets/department_category_grid.dart';
import 'widgets/department_promo_banner.dart';
import 'widgets/department_tab_bar.dart';
import 'widgets/editorial_lookbook_card.dart';
import 'widgets/home_hero_carousel.dart';
import 'widgets/home_section_header.dart';
import 'widgets/product_horizontal_list.dart';

class HomeScreen extends StatefulWidget {
  final ScrollController? scrollController;

  const HomeScreen({super.key, this.scrollController});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PageController _carouselController = PageController();
  late final ScrollController _scrollController =
      widget.scrollController ?? ScrollController();
  int _currentCarouselIndex = 0;
  String _selectedGender = 'home';

  final DepartmentRepository _deptRepo = DepartmentRepository();
  bool _didBootstrapStorefront = false;
  String? _lastRequestedForYouKey;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didBootstrapStorefront) {
      _didBootstrapStorefront = true;
      final deps = AppScope.of(context);
      final storefront = deps.storefrontController;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (storefront.hasLoaded && _selectedGender != 'home') {
          storefront.ensureDepartmentLoaded(_selectedGender);
        }
        _triggerForYouLoad(deps);
      });
    }
  }

  void _triggerForYouLoad(AppDependencies deps, {bool force = false}) {
    if (!deps.canFetchRecommendations) return;
    final departmentId = _selectedGender == 'home'
        ? null
        : deps.storefrontController.findDepartmentBySlug(_selectedGender)?.id;
    final requestKey = departmentId ?? 'home';
    if (!force && _lastRequestedForYouKey == requestKey) return;
    _lastRequestedForYouKey = requestKey;
    unawaited(
      deps.recommendationController.loadForYou(
        departmentId: departmentId,
        force: force,
      ),
    );
  }

  @override
  void dispose() {
    _carouselController.dispose();
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  void _onDepartmentSelected(String deptId) {
    setState(() {
      _selectedGender = deptId;
      _currentCarouselIndex = 0;
    });
    if (_carouselController.hasClients) {
      _carouselController.jumpToPage(0);
    }
    final deps = AppScope.of(context);
    if (deptId != 'home') {
      deps.storefrontController.ensureDepartmentLoaded(deptId);
    }
    _triggerForYouLoad(deps, force: true);
  }

  Future<void> _refresh() async {
    final deps = AppScope.of(context);
    final storefront = deps.storefrontController;
    await storefront.bootstrap(force: true);
    if (_selectedGender != 'home') {
      await storefront.ensureDepartmentLoaded(_selectedGender, force: true);
    }
    if (mounted) _triggerForYouLoad(deps, force: true);
  }

  void _navigateToCatalog({
    required String title,
    required String slug,
    String? categoryId,
    String? subcategoryId,
    bool? isNew,
    bool? isFeatured,
    bool autofocusSearch = false,
  }) {
    final storefront = AppScope.of(context).storefrontController;
    final dept = slug == 'all' ? null : storefront.findDepartmentBySlug(slug);
    final subs = storefront
        .categoriesForDepartmentSlug(slug)
        .where((c) => categoryId == null || c.id == categoryId)
        .expand((c) => c.subcategories)
        .toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(
          categorySlug: slug,
          categoryTitle: title,
          departmentId: dept?.id,
          categoryId: categoryId,
          subcategoryId: subcategoryId,
          isNew: isNew,
          isFeatured: isFeatured,
          subcategories: subs.isNotEmpty ? subs : null,
          autofocusSearch: autofocusSearch,
        ),
      ),
    );
  }

  void _navigateToProductDetail(Product product, String heroScope) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: product,
          heroTag: ProductCard.heroTagFor(heroScope, product),
        ),
      ),
    );
  }

  void _onRecommendedTap(
    AppDependencies deps,
    RecommendedProductItem item,
    int index,
  ) {
    if (deps.canFetchRecommendations) {
      unawaited(
        deps.recommendationController.trackClick(
          surface: RecommendationSurface.homeForYou,
          item: item,
          position: index,
        ),
      );
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: item.product,
          heroTag: ProductCard.heroTagFor('home_for_you', item.product),
          sourceSurface: RecommendationSurface.homeForYou,
          sourceStrategy: item.strategy,
        ),
      ),
    );
  }

  void _openSearch() {
    final isHomeTab = _selectedGender == 'home';
    _navigateToCatalog(
      title: isHomeTab
          ? 'Search Store'
          : 'Search ${_selectedGender.toUpperCase()}',
      slug: isHomeTab ? 'all' : _selectedGender,
      autofocusSearch: true,
    );
  }

  /// The hero sits behind the bar until the page scrolls past it.
  Widget _buildHeroAppBar(Widget hero) {
    final topInset = MediaQuery.paddingOf(context).top;
    final expandedHeight = HomeHeroCarousel.heightFor(context) - topInset;

    return ListenableBuilder(
      listenable: _scrollController,
      builder: (context, _) {
        // The photo fades over the last toolbar height, so the ink changes
        // halfway through that.
        final isOverPhoto =
            !_scrollController.hasClients ||
            _scrollController.offset < expandedHeight - kToolbarHeight * 1.5;
        final ink = isOverPhoto ? AppColors.white : AppColors.black;

        return SliverAppBar(
          pinned: true,
          centerTitle: true,
          expandedHeight: expandedHeight,
          backgroundColor: AppColors.background,
          systemOverlayStyle: isOverPhoto
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          shape: isOverPhoto
              ? null
              : const Border(bottom: BorderSide(color: AppColors.border)),
          title: AtelierWordmark(color: ink),
          actions: [
            IconButton(
              icon: Icon(Icons.search, color: ink, size: 22),
              tooltip: 'Search',
              onPressed: _openSearch,
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.pin,
            background: Stack(
              children: [
                hero,
                // Keeps the logo readable on light photos.
                IgnorePointer(
                  child: Container(
                    height: topInset + kToolbarHeight + AppSpacing.xxl,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.black.withValues(alpha: 0.55),
                          AppColors.black.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Semantics(
        button: true,
        child: Material(
          color: AppColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
            side: const BorderSide(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _openSearch,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  const Icon(
                    Icons.search,
                    size: 20,
                    color: AppColors.placeholder,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Search pieces, designers',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium.copyWith(
                        color: AppColors.placeholder,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final storefront = deps.storefrontController;
    final recController = deps.recommendationController;

    return ListenableBuilder(
      listenable: Listenable.merge([storefront, recController]),
      builder: (context, _) {
        final forYouFeed = recController.forYouFeed;
        final department = _deptRepo.getContent(_selectedGender);
        final allCategories = storefront.categoriesForDepartmentSlug(
          _selectedGender,
        );

        final bool isHomeTab = _selectedGender == 'home';
        final bool isAccessoryTab =
            StorefrontController.normalizeDepartmentSlug(_selectedGender) ==
            'accessories';

        final List<HeroBannerSlide> heroSlides =
            (isHomeTab && storefront.banners.isNotEmpty)
            ? storefront.banners
                  .map(
                    (b) => HeroBannerSlide(
                      isRedSplit: false,
                      tag: 'FEATURED',
                      title: b.title,
                      subtitle: b.subtitle,
                      image: b.imageUrl,
                      isAsset: b.imageUrl.startsWith('assets/'),
                      fallback: department.slides.isNotEmpty
                          ? department.slides.first.fallback
                          : '',
                      cta: 'EXPLORE',
                      category: b.title,
                      departmentSlug: b.linkType.toUpperCase() == 'DEPARTMENT'
                          ? b.linkTarget
                          : null,
                    ),
                  )
                  .toList()
            : department.slides;

        final List<Product> displayProducts;
        final List<Product> trendingProducts;

        if (isHomeTab) {
          final liveHome = storefront.homeProducts;
          displayProducts = liveHome.exclusiveProducts;
          trendingProducts = liveHome.bestSellingProducts;
        } else {
          final liveDept = storefront.productsForDepartmentSlug(
            _selectedGender,
          );
          if (liveDept != null &&
              (liveDept.newProducts.isNotEmpty ||
                  liveDept.trendingProducts.isNotEmpty)) {
            displayProducts = liveDept.newProducts;
            trendingProducts = liveDept.trendingProducts.isNotEmpty
                ? liveDept.trendingProducts
                : liveDept.newProducts;
          } else {
            displayProducts = const [];
            trendingProducts = const [];
          }
        }

        final shortcuts = allCategories
            .expand((c) => c.subcategories)
            .where((s) => !s.id.endsWith('_all'))
            .take(8)
            .map(CategoryHorizontalList.itemFor)
            .toList();

        final tiles = isHomeTab
            ? storefront.departments.map(_departmentTile).toList()
            : allCategories.map(DepartmentCategoryGrid.bannerFor).toList();

        final departmentName =
            _selectedGender[0].toUpperCase() + _selectedGender.substring(1);
        final String newArrivalsTitle = isHomeTab
            ? 'Exclusive Offers'
            : (isAccessoryTab
                  ? 'New in Accessories'
                  : 'New in $departmentName');

        final String trendingTitle = isHomeTab
            ? 'Best Selling'
            : (isAccessoryTab
                  ? 'Trending Accessories'
                  : 'Trending in $departmentName');

        final String categoriesTitle = isHomeTab
            ? 'Shop by Department'
            : (isAccessoryTab
                  ? 'Accessory Categories'
                  : '$departmentName Categories');

        final hero = HomeHeroCarousel(
          controller: _carouselController,
          slides: heroSlides,
          currentIndex: _currentCarouselIndex,
          promoColor: department.promoBox.color,
          onPageChanged: (idx) => setState(() => _currentCarouselIndex = idx),
          onSlideTap: (slide) => _navigateToCatalog(
            title: slide.category,
            slug: slide.departmentSlug ?? (isHomeTab ? 'all' : _selectedGender),
          ),
        );

        return Scaffold(
          backgroundColor: AppColors.background,
          body: RefreshIndicator(
            color: AppColors.black,
            edgeOffset: MediaQuery.paddingOf(context).top + kToolbarHeight,
            onRefresh: _refresh,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                _buildHeroAppBar(hero),
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DepartmentTabBar(
                        selectedDepartmentId: _selectedGender,
                        onDepartmentSelected: _onDepartmentSelected,
                      ),

                      _buildSearchField(),
                      if (shortcuts.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        CategoryHorizontalList(
                          items: shortcuts,
                          onItemTap: (pill) => _navigateToCatalog(
                            title: pill.label,
                            slug: isHomeTab ? 'all' : _selectedGender,
                            subcategoryId: pill.id,
                          ),
                        ),
                      ],

                      if (forYouFeed.isNotEmpty)
                        _buildForYouSection(
                          deps: deps,
                          feed: forYouFeed,
                          isHomeTab: isHomeTab,
                        ),

                      _buildProductSection(
                        storefront: storefront,
                        title: newArrivalsTitle,
                        subtitle:
                            'Handpicked daily from the world\'s finest ateliers and boutiques',
                        actionText: 'View all',
                        products: displayProducts,
                        heroScope: 'home_new',
                        onActionTap: () => _navigateToCatalog(
                          title: newArrivalsTitle,
                          slug: isHomeTab ? 'all' : _selectedGender,
                          isNew: isHomeTab ? null : true,
                          isFeatured: isHomeTab ? true : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      DepartmentPromoBanner(
                        promo: department.promoBox,
                        onTap: () => _navigateToCatalog(
                          title: isHomeTab
                              ? 'Flagship Sale'
                              : '$departmentName Sale',
                          slug: isHomeTab ? 'all' : _selectedGender,
                        ),
                      ),
                      _buildProductSection(
                        storefront: storefront,
                        title: trendingTitle,
                        actionText: 'View all',
                        products: trendingProducts,
                        heroScope: 'home_trending',
                        onActionTap: () => _navigateToCatalog(
                          title: trendingTitle,
                          slug: isHomeTab ? 'all' : _selectedGender,
                          // The backend has no best-selling filter for Home.
                          isFeatured: isHomeTab ? null : true,
                        ),
                      ),
                      if (tiles.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xxl),
                        HomeSectionHeader(
                          title: categoriesTitle,
                          actionText: 'Explore',
                          onActionTap: () => _navigateToCatalog(
                            title: isHomeTab ? 'All Products' : categoriesTitle,
                            slug: isHomeTab ? 'all' : _selectedGender,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        DepartmentCategoryGrid(
                          banners: tiles,
                          onBannerTap: (tile) => _navigateToCatalog(
                            title: tile.title,
                            slug: isHomeTab ? tile.slug : _selectedGender,
                            categoryId: isHomeTab ? null : tile.id,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxl),
                      EditorialLookbookCard(
                        lookbook: department.lookbook,
                        onViewLookbook: () => _navigateToCatalog(
                          title: department.lookbook.categoryTitle,
                          slug: isHomeTab ? 'all' : _selectedGender,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxxl),
                      TrustBadges(settings: storefront.settings),
                      SizedBox(
                        height:
                            MediaQuery.paddingOf(context).bottom +
                            AppSpacing.xxxl,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  CategoryBannerItem _departmentTile(DepartmentTaxonomy department) {
    final content = _deptRepo.getContent(department.slug);
    // Unknown departments fall back to Home content; don't borrow its photo.
    final slide = content.departmentId == 'home'
        ? null
        : content.slides.firstOrNull;
    return CategoryBannerItem(
      id: department.id,
      title: department.name,
      // The bundled banner assets don't show their department.
      imagePath: slide?.fallback ?? '',
      slug: department.slug,
    );
  }

  Widget _buildForYouSection({
    required AppDependencies deps,
    required RecommendationFeed feed,
    required bool isHomeTab,
  }) {
    if (deps.canFetchRecommendations) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (var i = 0; i < feed.items.length; i++) {
          unawaited(
            deps.recommendationController.trackImpression(
              surface: RecommendationSurface.homeForYou,
              item: feed.items[i],
              position: i,
            ),
          );
        }
      });
    }

    final products = feed.products;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xxxl),
        HomeSectionHeader(
          title: 'For You',
          subtitle: feed.strategy == RecommendationStrategy.trendingFallback
              ? 'Trending in stock right now'
              : 'Picked for your style',
          actionText: 'View all',
          onActionTap: () => _navigateToCatalog(
            title: 'For You',
            slug: isHomeTab ? 'all' : _selectedGender,
          ),
        ),
        const SizedBox(height: 12),
        ProductHorizontalList(
          products: products,
          heroScope: 'home_for_you',
          onProductTap: (product) {
            final index = feed.items.indexWhere(
              (item) => item.product.id == product.id,
            );
            if (index >= 0) {
              _onRecommendedTap(deps, feed.items[index], index);
            } else {
              _navigateToProductDetail(product, 'home_for_you');
            }
          },
        ),
      ],
    );
  }

  Widget _buildProductSection({
    required StorefrontController storefront,
    required String title,
    String? subtitle,
    required String actionText,
    required List<Product> products,
    required String heroScope,
    required VoidCallback onActionTap,
  }) {
    if (products.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.xxxl),
          HomeSectionHeader(
            title: title,
            subtitle: subtitle,
            actionText: actionText,
            onActionTap: onActionTap,
          ),
          const SizedBox(height: 12),
          if (storefront.isLoadingDepartment(_selectedGender))
            SizedBox(
              height: ProductCard.heightFor(context, 175),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: 3,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, _) => AppWireframe.productCard(width: 175),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Text(
                      storefront.errorMessage != null
                          ? 'Unable to load products right now.'
                          : 'No products available in this collection yet.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (storefront.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      AppButton.outlined(
                        text: 'REFRESH',
                        onPressed: _refresh,
                        height: 40,
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.xxxl),
        HomeSectionHeader(
          title: title,
          subtitle: subtitle,
          actionText: actionText,
          onActionTap: onActionTap,
        ),
        const SizedBox(height: 12),
        ProductHorizontalList(
          products: products,
          heroScope: heroScope,
          onProductTap: (product) =>
              _navigateToProductDetail(product, heroScope),
        ),
      ],
    );
  }
}
