import 'package:flutter/material.dart';
import '../../controllers/storefront_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/subcategory.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
import '../catalog/filter_bottom_sheet.dart';
import '../catalog/product_list_screen.dart';
import 'widgets/category_department_switcher.dart';
import 'widgets/category_pillar_card.dart';
import 'widgets/category_pillars_grid.dart';
import 'widgets/category_promo_banner.dart';

class CategoryScreen extends StatefulWidget {
  final VoidCallback? onNavigateToBag;
  final VoidCallback? onBack;

  const CategoryScreen({super.key, this.onNavigateToBag, this.onBack});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  bool _isGridView = false;
  String _selectedDepartment = 'women';
  final List<String> _fallbackDepartments = const ['WOMEN', 'MEN', 'KIDS'];
  bool _didInitStorefront = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitStorefront) {
      _didInitStorefront = true;
      final storefront = AppScope.of(context).storefrontController;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        storefront.ensureDepartmentLoaded(_selectedDepartment);
      });
    }
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  void _navigateToCatalog({
    required String slug,
    required String title,
    String? subcategory,
    String? pillar,
    RangeValues? priceRange,
    String? size,
    String? sort,
    String? categoryId,
    String? subcategoryId,
    bool? isNew,
    List<Subcategory>? subcategories,
  }) {
    final storefront = AppScope.of(context).storefrontController;
    final dept = storefront.findDepartmentBySlug(slug);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductListScreen(
          categorySlug: slug,
          categoryTitle: title,
          initialSubcategory: subcategory,
          initialPillar: pillar,
          initialPriceRange: priceRange,
          initialSize: size,
          initialSort: sort,
          departmentId: dept?.id,
          categoryId: categoryId,
          subcategoryId: subcategoryId,
          isNew: isNew,
          subcategories: subcategories,
        ),
      ),
    );
  }

  void _openFilter() {
    final storefront = AppScope.of(context).storefrontController;
    final currentDeptCategories = storefront.categoriesForDepartmentSlug(
      _selectedDepartment,
    );
    final categoryNames = currentDeptCategories.isNotEmpty
        ? currentDeptCategories.map((c) => c.title).toList()
        : const ['CLOTHES', 'SHOES', 'ACCESSORIES'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterBottomSheet(
        initialPrice: const RangeValues(0, 600),
        initialCategory: 'All',
        initialSize: null,
        availableCategories: categoryNames,
        onApplyWithSort: (priceRange, category, size, sort) {
          final matchedCat =
              (category == null || category.toLowerCase() == 'all')
              ? null
              : currentDeptCategories
                    .where((c) => c.title.toLowerCase() == category.toLowerCase())
                    .firstOrNull;
          final normalizedPillar =
              (category == null || category.toLowerCase() == 'all')
              ? null
              : category.toLowerCase();
          _navigateToCatalog(
            slug: _selectedDepartment,
            title: '${_selectedDepartment.toUpperCase()} Filtered',
            pillar: normalizedPillar,
            priceRange: priceRange,
            size: size,
            sort: sort,
            categoryId: matchedCat?.id,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final storefront = deps.storefrontController;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.background,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.black,
              size: 18,
            ),
            tooltip: 'Back',
            onPressed: _handleBack,
          ),
          title: Image.asset(
            'assets/images/logoDevs.png',
            height: 32,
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
                Icons.tune_outlined,
                color: AppColors.black,
                size: 22,
              ),
              tooltip: 'Filter',
              onPressed: _openFilter,
            ),
            ListenableBuilder(
              listenable: Listenable.merge([
                deps.authController,
                deps.cartController,
              ]),
              builder: (context, _) {
                final bagCount = deps.authController.isLoggedIn
                    ? deps.cartController.totalQuantity
                    : 0;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.black,
                        size: 22,
                      ),
                      tooltip: 'Shopping Bag',
                      onPressed: widget.onNavigateToBag,
                    ),
                    if (bagCount > 0)
                      Positioned(
                        top: 10,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: AppColors.alertRed,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 14,
                            minHeight: 14,
                          ),
                          child: Center(
                            child: Text(
                              '$bagCount',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: ListenableBuilder(
          listenable: storefront,
          builder: (context, _) {
            final departmentTabs = storefront.departments.isNotEmpty
                ? storefront.departments
                      .map((d) => d.name.toUpperCase())
                      .toList()
                : _fallbackDepartments;
            final categories = storefront.categoriesForDepartmentSlug(
              _selectedDepartment,
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CategoryDepartmentSwitcher(
                    departments: departmentTabs,
                    selectedDepartment: _selectedDepartment,
                    onDepartmentSelected: (dept) {
                      setState(() => _selectedDepartment = dept);
                      storefront.ensureDepartmentLoaded(dept);
                    },
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CATEGORY',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.headingLarge.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              [
                                _selectedDepartment.toUpperCase(),
                                if (categories.isNotEmpty)
                                  '${categories.length} CURATED ${categories.length == 1 ? 'PILLAR' : 'PILLARS'}',
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.0,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: [
                          InkWell(
                            onTap: () => setState(() => _isGridView = false),
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: !_isGridView
                                    ? AppColors.surfaceLight
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Icon(
                                Icons.crop_16_9_outlined,
                                size: 22,
                                color: !_isGridView
                                    ? AppColors.black
                                    : AppColors.placeholder,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => setState(() => _isGridView = true),
                            borderRadius: BorderRadius.circular(4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: _isGridView
                                    ? AppColors.surfaceLight
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Icon(
                                Icons.grid_view_sharp,
                                size: 20,
                                color: _isGridView
                                    ? AppColors.black
                                    : AppColors.placeholder,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (categories.isEmpty)
                    storefront.isLoadingDepartment(_selectedDepartment)
                        ? _buildWireframeContent()
                        : _buildEmptyCategoriesState(storefront)
                  else if (!_isGridView)
                    Column(
                      children: categories.map((cat) {
                        return CategoryPillarCard(
                          category: cat,
                          onTap: () => _navigateToCatalog(
                            slug: _selectedDepartment,
                            title: '${_selectedDepartment.toUpperCase()} ${cat.title}',
                            pillar: cat.id,
                            categoryId: cat.id,
                            subcategories: cat.subcategories.isNotEmpty
                                ? cat.subcategories
                                : null,
                          ),
                          onSubcategoryTap: (subName) {
                            final isAll = subName.startsWith('All');
                            final matchedSub = isAll
                                ? null
                                : cat.subcategories
                                      .where((s) => s.name == subName)
                                      .firstOrNull;
                            _navigateToCatalog(
                              slug: _selectedDepartment,
                              title: subName,
                              subcategory: isAll ? null : subName,
                              pillar: cat.id,
                              categoryId: cat.id,
                              subcategoryId: matchedSub?.id,
                            );
                          },
                        );
                      }).toList(),
                    )
                  else
                    CategoryPillarsGrid(
                      categories: categories,
                      onCategoryTap: (cat) => _navigateToCatalog(
                        slug: _selectedDepartment,
                        title: '${_selectedDepartment.toUpperCase()} ${cat.title}',
                        pillar: cat.id,
                        categoryId: cat.id,
                      ),
                      onNewInTap: () => _navigateToCatalog(
                        slug: _selectedDepartment,
                        title: '${_selectedDepartment.toUpperCase()} New Arrivals',
                        isNew: true,
                      ),
                    ),
                  const SizedBox(height: 28),
                  CategoryPromoBanner(
                    onBrowse: () => _navigateToCatalog(
                      slug: _selectedDepartment,
                      title:
                          '${_selectedDepartment.toUpperCase()} - The Minimal Wardrobe Edit',
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWireframeContent() {
    return Column(
      children: [
        AppWireframe.box(width: double.infinity, height: 110, borderRadius: AppRadius.md),
        const SizedBox(height: 14),
        AppWireframe.box(width: double.infinity, height: 110, borderRadius: AppRadius.md),
        const SizedBox(height: 14),
        AppWireframe.box(width: double.infinity, height: 110, borderRadius: AppRadius.md),
      ],
    );
  }

  Widget _buildEmptyCategoriesState(StorefrontController storefront) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            storefront.errorMessage != null
                ? 'Unable to load categories right now.'
                : 'No categories available for ${_selectedDepartment.toUpperCase()}.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'RETRY',
            onPressed: () =>
                storefront.ensureDepartmentLoaded(_selectedDepartment),
            height: 40,
          ),
        ],
      ),
    );
  }
}
