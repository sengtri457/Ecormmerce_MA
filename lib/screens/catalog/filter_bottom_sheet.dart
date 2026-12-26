import 'package:flutter/material.dart';
import '../../controllers/catalog_controller.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../widgets/app_button.dart';

class FilterBottomSheet extends StatefulWidget {
  /// The top of the price slider, which means "no upper limit".
  static const double maxPrice = 2000;
  static const fullPriceRange = RangeValues(0, maxPrice);

  final RangeValues initialPrice;
  final String? initialCategory;
  final String? initialSize;
  final String initialSort;
  final List<String>? availableCategories;
  final List<String>? availableSizes;
  final void Function(RangeValues price, String? category, String? size)?
  onApply;
  final void Function(
    RangeValues price,
    String? category,
    String? size,
    String sort,
  )?
  onApplyWithSort;

  const FilterBottomSheet({
    super.key,
    required this.initialPrice,
    this.initialCategory,
    this.initialSize,
    this.initialSort = CatalogSortOption.newest,
    this.availableCategories,
    this.availableSizes,
    this.onApply,
    this.onApplyWithSort,
  });

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  late RangeValues _currentRange;
  String? _selectedCategory;
  String? _selectedSize;
  late String _selectedSort;

  late final List<String> _categories;
  late final List<String> _sizes;

  @override
  void initState() {
    super.initState();
    _currentRange = widget.initialPrice;
    _selectedCategory = widget.initialCategory ?? 'All';
    _selectedSize = widget.initialSize;
    _selectedSort = widget.initialSort;

    if (widget.availableCategories != null &&
        widget.availableCategories!.isNotEmpty) {
      _categories = widget.availableCategories!.contains('All')
          ? widget.availableCategories!
          : ['All', ...widget.availableCategories!];
    } else {
      _categories = const ['All'];
    }

    _sizes =
        (widget.availableSizes != null && widget.availableSizes!.isNotEmpty)
        ? widget.availableSizes!
        : const ['XS', 'S', 'M', 'L', 'XL'];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.xl,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderDark,
                  borderRadius: BorderRadius.circular(AppRadius.circular),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'FILTER & SORT',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.headingMedium.copyWith(
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _currentRange = FilterBottomSheet.fullPriceRange;
                      _selectedCategory = 'All';
                      _selectedSize = null;
                      _selectedSort = CatalogSortOption.newest;
                    });
                  },
                  child: Text(
                    'RESET',
                    style: AppTypography.badge.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('SORT BY', style: AppTypography.formLabel),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: CatalogSortOption.values.map((option) {
                final isSel = _selectedSort == option.value;
                return ChoiceChip(
                  label: Text(
                    option.label,
                    // A chip measures its label before the web font arrives.
                    overflow: TextOverflow.visible,
                    style: AppTypography.bodySmall.copyWith(
                      color: isSel ? AppColors.white : AppColors.textPrimary,
                      fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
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
                      width: 1.0,
                    ),
                  ),
                  onSelected: (val) {
                    if (val) {
                      setState(() => _selectedSort = option.value);
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            Text('PRICE RANGE', style: AppTypography.formLabel),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '\$${_currentRange.start.round()}',
                  style: AppTypography.bodyMedium,
                ),
                Text(
                  '\$${_currentRange.end.round()}'
                  '${_currentRange.end >= FilterBottomSheet.maxPrice ? '+' : ''}',
                  style: AppTypography.bodyMedium,
                ),
              ],
            ),
            RangeSlider(
              values: _currentRange,
              min: 0,
              max: FilterBottomSheet.maxPrice,
              divisions: 40,
              activeColor: AppColors.black,
              inactiveColor: AppColors.border,
              onChanged: (values) {
                setState(() => _currentRange = values);
              },
            ),
            const SizedBox(height: 20),
            Text('CATEGORY', style: AppTypography.formLabel),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: _categories.map((cat) {
                final isSel = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(
                    cat,
                    // A chip measures its label before the web font arrives.
                    overflow: TextOverflow.visible,
                    style: AppTypography.bodySmall.copyWith(
                      color: isSel ? AppColors.white : AppColors.textPrimary,
                      fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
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
                      width: 1.0,
                    ),
                  ),
                  onSelected: (val) {
                    setState(() => _selectedCategory = val ? cat : 'All');
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('SIZE', style: AppTypography.formLabel),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: _sizes.map((sz) {
                final isSel = _selectedSize == sz;
                return ChoiceChip(
                  label: Text(
                    sz,
                    // A chip measures its label before the web font arrives.
                    overflow: TextOverflow.visible,
                    style: AppTypography.bodySmall.copyWith(
                      color: isSel ? AppColors.white : AppColors.textPrimary,
                      fontWeight: isSel ? FontWeight.w600 : FontWeight.w400,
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
                      width: 1.0,
                    ),
                  ),
                  onSelected: (val) {
                    setState(() => _selectedSize = val ? sz : null);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.xxxl),
            AppButton(
              text: 'APPLY FILTERS',
              onPressed: () {
                // Pop first: the callbacks may push a route, which pop would close instead.
                Navigator.pop(context);
                widget.onApplyWithSort?.call(
                  _currentRange,
                  _selectedCategory,
                  _selectedSize,
                  _selectedSort,
                );
                widget.onApply?.call(
                  _currentRange,
                  _selectedCategory,
                  _selectedSize,
                );
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      ),
    );
  }
}
