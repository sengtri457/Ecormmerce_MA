import 'dart:async';
import 'package:flutter/material.dart';
import '../../controllers/storefront_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/category_item.dart';
import '../../models/department_content.dart';
import '../../models/product.dart';
import '../../models/recommendation_models.dart';
import '../../services/department_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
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
  final Function(int) onNavigateTab;

  const HomeScreen({super.key, required this.onNavigateTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PageController _carouselController = PageController();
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
      final storefront = deps.storefrontController;
      if (storefront.departments.isNotEmpty) {
        storefront.ensureDepartmentLoaded(deptId);
      }
    }
    _triggerForYouLoad(deps, force: true);
  }

  void _navigateToCatalog({
    required String title,
    required String slug,
    String? subcategory,
    bool? isNew,
    bool? isFeatured,
  }) {
    final storefront = AppScope.of(context).storefrontController;
    final dept = slug == 'all' ? null : storefront.findDepartmentBySlug(slug);
    final deptCats = storefront.categoriesForDepartmentSlug(slug);
    final subs = deptCats.expand((c) => c.subcategories).toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(
          categorySlug: slug,
          categoryTitle: title,
          initialSubcategory: subcategory,
          departmentId: dept?.id,
          isNew: isNew,
          isFeatured: isFeatured,
          subcategories: subs.isNotEmpty ? subs : null,
        ),
      ),
    );
  }

  void _navigateToProductDetail(Product product) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(product: product)),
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
          sourceSurface: RecommendationSurface.homeForYou,
          sourceStrategy: item.strategy,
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

        final List<Subcategory> subcategories;
        final String activeCategoryTitle;

        if (isHomeTab) {
          activeCategoryTitle = 'FEATURED CATEGORIES';
          final dynamicSubs = allCategories
              .expand((c) => c.subcategories)
              .where((s) => !s.id.endsWith('_all'))
              .toList();
          subcategories = dynamicSubs.isNotEmpty
              ? dynamicSubs.take(8).toList()
              : const [];
        } else if (isAccessoryTab) {
          activeCategoryTitle = 'ACCESSORY STYLES';
          final cat = allCategories
              .where(
                (c) =>
                    c.id == 'accessories' ||
                    c.slug.contains('bag') ||
                    c.slug.contains('women'),
              )
              .firstOrNull;
          subcategories = cat?.subcategories ?? const [];
        } else {
          final cat = allCategories
              .where(
                (c) =>
                    c.department.toLowerCase() ==
                        _selectedGender.toLowerCase() ||
                    c.slug.toLowerCase() == _selectedGender.toLowerCase(),
              )
              .firstOrNull;
          activeCategoryTitle = cat?.name ?? _selectedGender.toUpperCase();
          subcategories = cat?.subcategories ?? const [];
        }

        final String newArrivalsTitle = isHomeTab
            ? 'EXCLUSIVE OFFERS'
            : (isAccessoryTab
                  ? 'NEW IN ACCESSORIES'
                  : 'NEW IN ${_selectedGender.toUpperCase()}');

        final String trendingTitle = isHomeTab
            ? 'BEST SELLING'
            : (isAccessoryTab
                  ? 'TRENDING ACCESSORIES'
                  : 'TRENDING IN ${_selectedGender.toUpperCase()}');

        final String categoriesTitle = isHomeTab
            ? 'EXPLORE CATEGORIES'
            : (isAccessoryTab
                  ? 'ACCESSORY CATEGORIES'
                  : '${_selectedGender.toUpperCase()} CATEGORIES');

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.background,
            elevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(Icons.search, color: AppColors.black, size: 22),
              onPressed: () => _navigateToCatalog(
                title: isHomeTab
                    ? 'Search Store'
                    : 'Search ${_selectedGender.toUpperCase()}',
                slug: isHomeTab ? 'all' : _selectedGender,
              ),
            ),
            title: Image.asset(
              'assets/images/logoDevs.png',
              height: 40,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Text(
                'MA STUDIO',
                style: AppTypography.headingLarge.copyWith(
                  fontSize: 22,
                  letterSpacing: 3.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.shopping_bag_outlined,
                  color: AppColors.black,
                  size: 22,
                ),
                onPressed: () => widget.onNavigateTab(4),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DepartmentTabBar(
                  selectedDepartmentId: _selectedGender,
                  onDepartmentSelected: _onDepartmentSelected,
                ),

                const SizedBox(height: AppSpacing.md),
                HomeHeroCarousel(
                  controller: _carouselController,
                  slides: heroSlides,
                  currentIndex: _currentCarouselIndex,
                  promoColor: department.promoBox.color,
                  onPageChanged: (idx) =>
                      setState(() => _currentCarouselIndex = idx),
                  onSlideTap: (slide) => _navigateToCatalog(
                    title: slide.category,
                    slug: isHomeTab ? 'all' : _selectedGender,
                  ),
                ),

                if (subcategories.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.lg),
                  CategoryHorizontalList(
                    department: _selectedGender,
                    onItemTap: (pill) => _navigateToCatalog(
                      title: pill.label,
                      slug: isHomeTab ? 'all' : _selectedGender,
                      subcategory: pill.id,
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
                  actionText: 'VIEW ALL',
                  products: displayProducts,
                  onActionTap: () => _navigateToCatalog(
                    title: newArrivalsTitle,
                    slug: isHomeTab ? 'all' : _selectedGender,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                DepartmentPromoBanner(
                  promo: department.promoBox,
                  onTap: () => _navigateToCatalog(
                    title: isHomeTab
                        ? 'Flagship Sale'
                        : '${_selectedGender.toUpperCase()} Sale',
                    slug: isHomeTab ? 'all' : _selectedGender,
                  ),
                ),
                _buildProductSection(
                  storefront: storefront,
                  title: trendingTitle,
                  actionText: 'VIEW ALL',
                  products: trendingProducts,
                  onActionTap: () => _navigateToCatalog(
                    title: trendingTitle,
                    slug: isHomeTab ? 'all' : _selectedGender,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                HomeSectionHeader(
                  title: categoriesTitle,
                  actionText: 'EXPLORE',
                  onActionTap: () => _navigateToCatalog(
                    title: activeCategoryTitle,
                    slug: isHomeTab ? 'all' : _selectedGender,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DepartmentCategoryGrid(
                  onBannerTap: (banner) => _navigateToCatalog(
                    title: banner.title,
                    slug: banner.slug,
                  ),
                ),
                EditorialLookbookCard(
                  lookbook: department.lookbook,
                  onViewLookbook: () => _navigateToCatalog(
                    title: department.lookbook.categoryTitle,
                    slug: isHomeTab ? 'all' : _selectedGender,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxxl),
                TrustBadges(settings: storefront.settings),
              ],
            ),
          ),
        );
      },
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
        const SizedBox(height: 24),
        HomeSectionHeader(
          title: 'FOR YOU',
          subtitle: feed.strategy == RecommendationStrategy.trendingFallback
              ? 'Trending in stock right now'
              : 'Picked for your style',
          actionText: 'VIEW ALL',
          onActionTap: () => _navigateToCatalog(
            title: 'FOR YOU',
            slug: isHomeTab ? 'all' : _selectedGender,
          ),
        ),
        const SizedBox(height: 12),
        ProductHorizontalList(
          products: products,
          onProductTap: (product) {
            final index = feed.items.indexWhere(
              (item) => item.product.id == product.id,
            );
            if (index >= 0) {
              _onRecommendedTap(deps, feed.items[index], index);
            } else {
              _navigateToProductDetail(product);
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
    required VoidCallback onActionTap,
    String buttonText = 'Shop Now',
  }) {
    if (products.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          HomeSectionHeader(
            title: title,
            subtitle: subtitle,
            actionText: actionText,
            onActionTap: onActionTap,
          ),
          const SizedBox(height: 12),
          if (storefront.isBootstrapping)
            SizedBox(
              height: 252,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: 3,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, _) => AppWireframe.productCard(width: 150),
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
                        onPressed: () => storefront.bootstrap(force: true),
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
        const SizedBox(height: 24),
        HomeSectionHeader(
          title: title,
          subtitle: subtitle,
          actionText: actionText,
          onActionTap: onActionTap,
        ),
        const SizedBox(height: 12),
        ProductHorizontalList(
          products: products,
          onProductTap: _navigateToProductDetail,
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppButton.outlined(
            text: buttonText,
            onPressed: onActionTap,
            height: 44,
            uppercase: false,
          ),
        ),
      ],
    );
  }
}
