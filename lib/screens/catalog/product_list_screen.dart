import 'package:flutter/material.dart';
import '../../controllers/catalog_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_typography.dart';
import '../../models/subcategory.dart';
import '../../repositories/catalog_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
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
  final String? initialSize;
  final String? initialSort;
  final String? departmentId;
  final String? categoryId;
  final String? subcategoryId;
  final bool? isNew;
  final bool? isFeatured;
  final List<Subcategory>? subcategories;

  const ProductListScreen({
    super.key,
    this.categorySlug = 'women',
    this.categoryTitle = 'Women Collection',
    this.initialSubcategory,
    this.initialPillar,
    this.initialPriceRange,
    this.initialSize,
    this.initialSort,
    this.departmentId,
    this.categoryId,
    this.subcategoryId,
    this.isNew,
    this.isFeatured,
    this.subcategories,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  CatalogController? _catalogController;
  bool _isGridView = true;
  late String _selectedSubcategoryId;
  late RangeValues _priceRange;
  String? _sizeFilter;
  late String _sort;
  String? _selectedFilterCategory;
  List<Subcategory> _subcategories = const [];
  bool _didInit = false;

  @override
  void initState() {
    super.initState();
    _selectedSubcategoryId =
        widget.subcategoryId ?? widget.initialSubcategory ?? 'all';
    _priceRange = widget.initialPriceRange ?? const RangeValues(0, 600);
    _sizeFilter = widget.initialSize;
    _sort = widget.initialSort ?? CatalogSortOption.newest;
    _scrollController.addListener(_onScroll);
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
        maxPrice: _priceRange.end < 600 ? _priceRange.end : null,
        sizes: _sizeFilter != null ? [_sizeFilter!] : const [],
        isNew: widget.isNew,
        isFeatured: widget.isFeatured,
        sort: _sort,
      ),
    );
  }

  void _onScroll() {
    final controller = _catalogController;
    if (controller == null || !_scrollController.hasClients) return;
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
    _catalogController?.dispose();
    super.dispose();
  }

  void _openFilterBottomSheet(List<Subcategory> chips) {
    final controller = _catalogController;
    if (controller == null) return;

    final availableCategoryNames = chips
        .where((s) => s.id != 'all')
        .map((s) => s.name)
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterBottomSheet(
        initialPrice: _priceRange,
        initialCategory: _selectedFilterCategory ?? 'All',
        initialSize: _sizeFilter,
        initialSort: _sort,
        availableCategories: availableCategoryNames,
        availableSizes: controller.availableSizes,
        onApplyWithSort: (price, cat, size, sort) {
          String? nextSubId;
          bool clearSub = false;
          if (cat == null || cat == 'All') {
            clearSub = true;
            _selectedSubcategoryId = 'all';
          } else {
            final matched = chips
                .where((s) => s.name.toLowerCase() == cat.toLowerCase())
                .firstOrNull;
            if (matched != null && matched.id != 'all') {
              nextSubId = matched.id;
              _selectedSubcategoryId = matched.id;
            }
          }

          setState(() {
            _priceRange = price;
            _sizeFilter = size;
            _sort = sort;
            _selectedFilterCategory = cat;
          });

          controller.applyFilters(
            subcategoryId: nextSubId,
            clearSubcategory: clearSub,
            minPrice: price.start > 0 ? price.start : null,
            clearMinPrice: price.start <= 0,
            maxPrice: price.end < 600 ? price.end : null,
            clearMaxPrice: price.end >= 600,
            sizes: size != null ? [size] : const [],
            sort: sort,
          );
        },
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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.categoryTitle.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.headingSmall.copyWith(letterSpacing: 1.2),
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
                    borderRadius: BorderRadius.circular(6),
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
                          style: AppTypography.bodyMedium,
                          onChanged: (value) {
                            setState(() {});
                            controller.onSearchChanged(value);
                          },
                          decoration: const InputDecoration(
                            hintText: 'Search collection, designer...',
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_searchController.text.isNotEmpty)
                        IconButton(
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
                    ],
                  ),
                ),
              ),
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
                          borderRadius: BorderRadius.circular(4),
                          side: BorderSide(
                            color: isSel ? AppColors.black : AppColors.border,
                          ),
                        ),
                        onSelected: (val) {
                          if (!val) return;
                          setState(() => _selectedSubcategoryId = sub.id);
                          controller.applyFilters(
                            subcategoryId: sub.id == 'all' ? null : sub.id,
                            clearSubcategory: sub.id == 'all',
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
                onToggleView: () => setState(() => _isGridView = !_isGridView),
                onOpenFilter: () => _openFilterBottomSheet(chips),
              ),
              const Divider(height: 1, color: AppColors.border),
              Expanded(child: _buildBody(controller)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody(CatalogController controller) {
    final products = controller.products;

    if (controller.isLoading && products.isEmpty) {
      return GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.58,
          crossAxisSpacing: 14,
          mainAxisSpacing: 20,
        ),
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
                'UNABLE TO LOAD PRODUCTS',
                style: AppTypography.headingSmall,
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
                child: AppButton(
                  text: 'RETRY',
                  onPressed: controller.retry,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (products.isEmpty) {
      return const CatalogEmptyState();
    }

    if (_isGridView) {
      return CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.58,
                crossAxisSpacing: 14,
                mainAxisSpacing: 20,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final prod = products[index];
                  return ProductCard(
                    product: prod,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProductDetailScreen(product: prod),
                        ),
                      );
                    },
                  );
                },
                childCount: products.length,
              ),
            ),
          ),
          if (controller.isLoadingMore)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.black,
                  ),
                ),
              ),
            ),
        ],
      );
    }

    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      itemCount: products.length + (controller.isLoadingMore ? 1 : 0),
      separatorBuilder: (_, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index >= products.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.black,
              ),
            ),
          );
        }
        final prod = products[index];
        return ProductCard(
          product: prod,
          isHorizontal: true,
          onTap: () {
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
