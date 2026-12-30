import 'package:flutter/material.dart';
import '../../controllers/catalog_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/quick_add_helper.dart';
import '../../models/subcategory.dart';
import '../../repositories/catalog_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/load_more_footer.dart';
import '../../widgets/product_card.dart';
import '../product/product_detail_screen.dart';
import 'filter_bottom_sheet.dart';
import 'widgets/catalog_empty_state.dart';
import 'widgets/catalog_toolbar.dart';

class ProductListScreen extends StatefulWidget {
  final String categorySlug;
  final String categoryTitle;
  final String? initialSubcategory;
  final String? initialPillar;
  final RangeValues? initialPriceRange;
  final List<String> initialSizes;
  final bool initialInStock;
  final String? initialSort;
  final String? departmentId;
  final String? categoryId;
  final String? subcategoryId;
  final bool? isNew;
  final bool? isFeatured;
  final List<Subcategory>? subcategories;
  final bool autofocusSearch;

  const ProductListScreen({
    super.key,
    this.categorySlug = 'women',
    this.categoryTitle = 'Women collection',
    this.initialSubcategory,
    this.initialPillar,
    this.initialPriceRange,
    this.initialSizes = const [],
    this.initialInStock = false,
    this.initialSort,
    this.departmentId,
    this.categoryId,
    this.subcategoryId,
    this.isNew,
    this.isFeatured,
    this.subcategories,
    this.autofocusSearch = false,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();

  CatalogController? _catalogController;
  bool _isGridView = true;
  late String _selectedSubcategoryId;
  late RangeValues _priceRange;
  late List<String> _sizeFilters;
  List<String> _colorFilters = const [];
  late bool _inStock;
  late String _sort;
  List<Subcategory> _subcategories = const [];
  bool _didInit = false;

  @override
  void initState() {
    super.initState();
    _selectedSubcategoryId =
        widget.subcategoryId ?? widget.initialSubcategory ?? 'all';
    _priceRange = widget.initialPriceRange ?? FilterBottomSheet.fullPriceRange;
    _sizeFilters = widget.initialSizes;
    _inStock = widget.initialInStock;
    _sort = widget.initialSort ?? CatalogSortOption.newest;
    _scrollController.addListener(_onScroll);
    _searchFocus.addListener(_onSearchFocusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    final storefront = deps.storefrontController;
    final resolvedDeptId =
        widget.departmentId ??
        (widget.categorySlug.toLowerCase() == 'all'
            ? null
            : storefront.findDepartmentBySlug(widget.categorySlug)?.id);

    if (widget.subcategories != null) {
      _subcategories = widget.subcategories!;
    } else {
      final deptCategories = storefront.categoriesForDepartmentSlug(
        widget.categorySlug,
      );
      if (widget.categoryId != null) {
        final match = deptCategories
            .where((c) => c.id == widget.categoryId)
            .firstOrNull;
        _subcategories = match?.subcategories ?? const [];
      } else {
        _subcategories = deptCategories.expand((c) => c.subcategories).toList();
      }
    }

    _catalogController = deps.createCatalogController();
    _catalogController!.initialize(
      initialQuery: CatalogProductQuery(
        departmentId: resolvedDeptId,
        categoryId: widget.categoryId,
        subcategoryId: _selectedSubcategoryId == 'all'
            ? null
            : _selectedSubcategoryId,
        minPrice: _priceRange.start > 0 ? _priceRange.start : null,
        maxPrice: _priceRange.end < FilterBottomSheet.maxPrice
            ? _priceRange.end
            : null,
        sizes: _sizeFilters,
        inStock: _inStock,
        isNew: widget.isNew,
        isFeatured: widget.isFeatured,
        sort: _sort,
      ),
    );
  }

  void _onSearchFocusChanged() {
    if (mounted) setState(() {});
  }

  void _rememberSearch() =>
      AppScope.of(context).recentSearchesStore.record(_searchController.text);

  void _searchFor(String term) {
    _searchController.text = term;
    _rememberSearch();
    _searchFocus.unfocus();
    _catalogController!.onSearchChanged(term);
  }

  void _onScroll() {
    final controller = _catalogController;
    if (controller == null || !_scrollController.hasClients) return;
    if (controller.loadMoreError != null) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      controller.loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _catalogController?.dispose();
    super.dispose();
  }

  String get _selectedSubcategoryName =>
      _subcategories
          .where((s) => s.id == _selectedSubcategoryId)
          .firstOrNull
          ?.name ??
      'All';

  void _updateFilters(VoidCallback change) {
    setState(change);
    final allSubcategories = _selectedSubcategoryId == 'all';
    final minPrice = _priceRange.start;
    final maxPrice = _priceRange.end;
    _catalogController!.applyFilters(
      subcategoryId: allSubcategories ? null : _selectedSubcategoryId,
      clearSubcategory: allSubcategories,
      minPrice: minPrice > 0 ? minPrice : null,
      clearMinPrice: minPrice <= 0,
      maxPrice: maxPrice < FilterBottomSheet.maxPrice ? maxPrice : null,
      clearMaxPrice: maxPrice >= FilterBottomSheet.maxPrice,
      sizes: _sizeFilters,
      colors: _colorFilters,
      inStock: _inStock,
      sort: _sort,
    );
  }

  Future<void> _refresh() async {
    final controller = _catalogController!;
    await controller.loadInitial();
    // With no products on screen, the error page already says this.
    final error = controller.errorMessage;
    if (!mounted || error == null || controller.products.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedSubcategoryId = 'all';
      _priceRange = FilterBottomSheet.fullPriceRange;
      _sizeFilters = const [];
      _colorFilters = const [];
      _inStock = false;
      _sort = CatalogSortOption.newest;
    });
    _catalogController!.resetFilters();
  }

  /// Each active filter's label, and the change that removes it.
  List<(String, VoidCallback)> get _activeFilters {
    final min = '\$${_priceRange.start.round()}';
    final max = '\$${_priceRange.end.round()}';
    final hasMin = _priceRange.start > 0;
    final hasMax = _priceRange.end < FilterBottomSheet.maxPrice;
    return [
      if (_selectedSubcategoryId != 'all')
        (_selectedSubcategoryName, () => _selectedSubcategoryId = 'all'),
      if (hasMin || hasMax)
        (
          hasMin && hasMax
              ? '$min – $max'
              : hasMin
              ? 'From $min'
              : 'Up to $max',
          () => _priceRange = FilterBottomSheet.fullPriceRange,
        ),
      for (final size in _sizeFilters)
        ('Size $size', () => _sizeFilters = [..._sizeFilters]..remove(size)),
      for (final color in _colorFilters)
        (color, () => _colorFilters = [..._colorFilters]..remove(color)),
      if (_inStock) ('In stock', () => _inStock = false),
      if (_sort != CatalogSortOption.newest)
        (
          CatalogSortOption.values
                  .where((o) => o.value == _sort)
                  .firstOrNull
                  ?.label ??
              'Sorted',
          () => _sort = CatalogSortOption.newest,
        ),
    ];
  }

  void _openFilterBottomSheet() {
    final controller = _catalogController;
    if (controller == null) return;

    final currentCategory = _selectedSubcategoryName;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterBottomSheet(
        initialPrice: _priceRange,
        initialCategory: currentCategory,
        initialSizes: _sizeFilters,
        initialColors: _colorFilters,
        initialInStock: _inStock,
        initialSort: _sort,
        availableCategories: _subcategories.map((s) => s.name).toSet().toList(),
        availableSizes: controller.availableSizes,
        availableColors: controller.availableColors,
        onApplyWithSort:
            (
              price,
              cat,
              sizes,
              sort, {
              required colors,
              required inStock,
            }) => _updateFilters(() {
              // Names can repeat, so only look the id up when the name changed.
              if (cat != currentCategory) {
                _selectedSubcategoryId =
                    _subcategories
                        .where((s) => s.name == cat)
                        .firstOrNull
                        ?.id ??
                    'all';
              }
              _priceRange = price;
              _sizeFilters = sizes;
              _colorFilters = colors;
              _inStock = inStock;
              _sort = sort;
            }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _catalogController!;
    final chips = [
      const Subcategory(id: 'all', name: 'All'),
      ..._subcategories,
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: AppColors.black,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.categoryTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final products = controller.products;
          final displayCount = controller.totalElements > 0
              ? controller.totalElements
              : products.length;
          final activeFilters = _activeFilters;
          final showSuggestions =
              _searchFocus.hasFocus &&
              _searchController.text.trim().isEmpty &&
              (_recentSearches.isNotEmpty || _trendingSearches.isNotEmpty);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 46),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.search,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocus,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _rememberSearch(),
                          autofocus: widget.autofocusSearch,
                          // Otherwise the keyboard reopens on the way back
                          // from a product.
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          style: AppTypography.bodyMedium,
                          onChanged: (value) {
                            setState(() {});
                            controller.onSearchChanged(value);
                          },
                          decoration: const InputDecoration(
                            hintText: 'Search clothes or brands',
                            hintStyle: TextStyle(color: AppColors.placeholder),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        TextFieldTapRegion(
                          child: IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(
                              Icons.close,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                              controller.onSearchChanged('');
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (showSuggestions)
                Expanded(child: _buildSearchSuggestions())
              else ...[
                if (chips.length > 1)
                  SizedBox(
                    height: 50,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: chips.length,
                      separatorBuilder: (_, index) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final sub = chips[index];
                        final isSel = _selectedSubcategoryId == sub.id;
                        return ChoiceChip(
                          label: Text(
                            sub.name,
                            // A chip measures its label before the web font arrives.
                            overflow: TextOverflow.visible,
                            style: AppTypography.bodySmall.copyWith(
                              color: isSel
                                  ? AppColors.white
                                  : AppColors.textPrimary,
                              fontWeight: isSel
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                          selected: isSel,
                          selectedColor: AppColors.black,
                          checkmarkColor: AppColors.white,
                          backgroundColor: AppColors.surfaceLight,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            side: BorderSide(
                              color: isSel ? AppColors.black : AppColors.border,
                            ),
                          ),
                          onSelected: (val) {
                            if (!val) return;
                            _updateFilters(
                              () => _selectedSubcategoryId = sub.id,
                            );
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 8),
                CatalogToolbar(
                  itemCount: displayCount,
                  isGridView: _isGridView,
                  onToggleView: () =>
                      setState(() => _isGridView = !_isGridView),
                  onOpenFilter: _openFilterBottomSheet,
                  activeFilterCount: activeFilters.length,
                ),
                if (activeFilters.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final (label, remove) in activeFilters)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InputChip(
                              label: Text(
                                label,
                                style: AppTypography.bodySmall,
                              ),
                              backgroundColor: AppColors.surfaceLight,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                side: const BorderSide(color: AppColors.border),
                              ),
                              deleteIcon: const Icon(Icons.close, size: 16),
                              deleteButtonTooltipMessage: 'Remove $label',
                              onDeleted: () => _updateFilters(remove),
                            ),
                          ),
                      ],
                    ),
                  ),
                const Divider(height: 1, color: AppColors.border),
                Expanded(
                  child: RefreshIndicator(
                    color: AppColors.black,
                    onRefresh: _refresh,
                    child: _buildBody(controller, activeFilters.isNotEmpty),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  SliverGridDelegate _gridDelegate() =>
      SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 14,
        mainAxisSpacing: 20,
        mainAxisExtent: ProductCard.heightFor(
          context,
          (MediaQuery.sizeOf(context).width - 2 * 16 - 14) / 2,
        ),
      );

  List<String> get _recentSearches =>
      AppScope.of(context).recentSearchesStore.items;

  /// Best sellers, because the backend has no list of popular searches.
  Set<String> get _trendingSearches => AppScope.of(context)
      .storefrontController
      .homeProducts
      .bestSellingProducts
      .take(6)
      .map((product) => product.title)
      .toSet();

  Widget _buildSearchSuggestions() {
    final store = AppScope.of(context).recentSearchesStore;
    final recent = _recentSearches;
    final trending = _trendingSearches;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      // Otherwise a tap here closes the panel before it lands.
      child: TextFieldTapRegion(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (recent.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recent searches',
                        style: AppTypography.headingMedium,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(store.clear),
                      child: Text('Clear', style: AppTypography.bodySmall),
                    ),
                  ],
                ),
                for (final term in recent)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(
                      Icons.history,
                      size: 20,
                      color: AppColors.textMuted,
                    ),
                    minLeadingWidth: 20,
                    title: Text(term, style: AppTypography.bodyMedium),
                    trailing: IconButton(
                      tooltip: 'Remove $term',
                      icon: const Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      onPressed: () => setState(() => store.remove(term)),
                    ),
                    onTap: () => _searchFor(term),
                  ),
                const SizedBox(height: AppSpacing.xl),
              ],
              if (trending.isNotEmpty) ...[
                Text('Trending', style: AppTypography.headingMedium),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final term in trending)
                      ActionChip(
                        label: Text(
                          term,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                        backgroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        onPressed: () => _searchFor(term),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(CatalogController controller, bool hasActiveFilters) {
    final products = controller.products;

    if (controller.isLoading && products.isEmpty) {
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: _gridDelegate(),
        itemCount: 4,
        itemBuilder: (_, _) => AppWireframe.productCard(width: 160),
      );
    }

    if (controller.errorMessage != null && products.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: AppColors.placeholder,
              ),
              const SizedBox(height: 12),
              Text(
                'Unable to load products',
                textAlign: TextAlign.center,
                style: AppTypography.displaySmall,
              ),
              const SizedBox(height: 6),
              Text(
                controller.errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 160,
                child: AppButton(text: 'Retry', onPressed: controller.retry),
              ),
            ],
          ),
        ),
      );
    }

    if (products.isEmpty) {
      return CatalogEmptyState(
        onResetFilters: hasActiveFilters || _searchController.text.isNotEmpty
            ? _resetFilters
            : null,
      );
    }

    final hasFooter =
        controller.isLoadingMore || controller.loadMoreError != null;
    final footer = LoadMoreFooter(
      error: controller.loadMoreError,
      onRetry: controller.loadMore,
    );

    if (_isGridView) {
      return CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            sliver: SliverGrid(
              gridDelegate: _gridDelegate(),
              delegate: SliverChildBuilderDelegate((context, index) {
                final prod = products[index];
                return ProductCard(
                  product: prod,
                  heroScope: 'catalog',
                  onQuickAdd: () => QuickAddHelper.open(context, prod),
                  onTap: () {
                    _rememberSearch();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(
                          product: prod,
                          heroTag: ProductCard.heroTagFor('catalog', prod),
                        ),
                      ),
                    );
                  },
                );
              }, childCount: products.length),
            ),
          ),
          if (hasFooter) SliverToBoxAdapter(child: footer),
        ],
      );
    }

    return ListView.separated(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: products.length + (hasFooter ? 1 : 0),
      separatorBuilder: (_, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index >= products.length) return footer;
        final prod = products[index];
        return ProductCard(
          product: prod,
          isHorizontal: true,
          onTap: () {
            _rememberSearch();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductDetailScreen(product: prod),
              ),
            );
          },
        );
      },
    );
  }
}
