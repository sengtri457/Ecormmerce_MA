import 'package:flutter/material.dart';
import '../../controllers/catalog_controller.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../widgets/app_button.dart';
import '../../widgets/atelier_glass_surface.dart';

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
  static const double _footerHeight = 52 + 2 * AppSpacing.md + 2;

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

  void _reset() {
    setState(() {
      _currentRange = FilterBottomSheet.fullPriceRange;
      _selectedCategory = 'All';
      _selectedSize = null;
      _selectedSort = CatalogSortOption.newest;
    });
  }

  void _apply() {
    // Pop first: the callbacks may push a route, which pop would close instead.
    Navigator.pop(context);
    widget.onApplyWithSort?.call(
      _currentRange,
      _selectedCategory,
      _selectedSize,
      _selectedSort,
    );
    widget.onApply?.call(_currentRange, _selectedCategory, _selectedSize);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(top: AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.borderDark,
                borderRadius: BorderRadius.circular(AppRadius.circular),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Text('Filter & Sort', style: AppTypography.displaySmall),
          ),
          const Divider(),
          Flexible(
            child: Stack(
              children: [
                SingleChildScrollView(
                  // The last choices scroll clear of the glass footer.
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.lg +
                        _footerHeight +
                        MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _choices('SORT BY', [
                        for (final option in CatalogSortOption.values)
                          _choice(
                            option.label,
                            isSelected: _selectedSort == option.value,
                            onSelected: (isOn) {
                              if (isOn) _selectedSort = option.value;
                            },
                          ),
                      ]),
                      const SizedBox(height: AppSpacing.xxl),
                      Text('PRICE RANGE', style: AppTypography.formLabel),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '\$${_currentRange.start.round()}',
                            style: AppTypography.price(),
                          ),
                          Text(
                            '\$${_currentRange.end.round()}'
                            '${_currentRange.end >= FilterBottomSheet.maxPrice ? '+' : ''}',
                            style: AppTypography.price(),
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
                      const SizedBox(height: AppSpacing.lg),
                      _choices('CATEGORY', [
                        for (final category in _categories)
                          _choice(
                            category,
                            isSelected: _selectedCategory == category,
                            onSelected: (isOn) =>
                                _selectedCategory = isOn ? category : 'All',
                          ),
                      ]),
                      const SizedBox(height: AppSpacing.xxl),
                      _choices('SIZE', [
                        for (final size in _sizes)
                          _choice(
                            size,
                            isSelected: _selectedSize == size,
                            onSelected: (isOn) =>
                                _selectedSize = isOn ? size : null,
                          ),
                      ]),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AtelierGlassSurface(
                    customBorderRadius: BorderRadius.zero,
                    blurSigma: 16,
                    tintColor: AppColors.white,
                    showShadow: false,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.md,
                        ),
                        child: Row(
                          spacing: AppSpacing.md,
                          children: [
                            Expanded(
                              child: AppButton.outlined(
                                text: 'RESET',
                                uppercase: true,
                                height: 52,
                                onPressed: _reset,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: AppButton(
                                text: 'APPLY FILTERS',
                                onPressed: _apply,
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _choices(String title, List<Widget> chips) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: AppTypography.formLabel),
      const SizedBox(height: AppSpacing.sm),
      Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: chips),
    ],
  );

  Widget _choice(
    String label, {
    required bool isSelected,
    required ValueChanged<bool> onSelected,
  }) {
    return ChoiceChip(
      label: Text(
        label,
        // A chip measures its label before the web font arrives.
        overflow: TextOverflow.visible,
        style: AppTypography.bodySmall.copyWith(
          color: isSelected ? AppColors.white : AppColors.textPrimary,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      selected: isSelected,
      selectedColor: AppColors.black,
      checkmarkColor: AppColors.white,
      backgroundColor: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        side: BorderSide(
          color: isSelected ? AppColors.black : AppColors.border,
        ),
      ),
      onSelected: (isOn) => setState(() => onSelected(isOn)),
    );
  }
}
