import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/di/app_scope.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../models/product.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/sheet_handle.dart';

class SelectedVariantResult {
  final String size;
  final String color;
  final ProductVariant? variant;

  const SelectedVariantResult({
    required this.size,
    required this.color,
    this.variant,
  });
}

class SizePickerBottomSheet extends StatefulWidget {
  final Product product;
  final String? initialSize;
  final String? initialColor;
  final ValueChanged<String>? onSizeSelected;
  final ValueChanged<SelectedVariantResult>? onVariantConfirmed;
  final VoidCallback? onGoToBag;
  final bool addToBagOnConfirm;
  final bool requireInStock;
  final bool returnVariantResult;
  final String? confirmButtonText;

  const SizePickerBottomSheet({
    super.key,
    required this.product,
    this.initialSize,
    this.initialColor,
    this.onSizeSelected,
    this.onVariantConfirmed,
    this.onGoToBag,
    this.addToBagOnConfirm = true,
    this.requireInStock = false,
    this.returnVariantResult = false,
    this.confirmButtonText,
  });

  static Future<String?> show(
    BuildContext context, {
    required Product product,
    String? initialSize,
    String? initialColor,
    VoidCallback? onGoToBag,
    bool addToBagOnConfirm = true,
    bool requireInStock = false,
    String? confirmButtonText,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SizePickerBottomSheet(
        product: product,
        initialSize: initialSize,
        initialColor: initialColor,
        onGoToBag: onGoToBag,
        addToBagOnConfirm: addToBagOnConfirm,
        requireInStock: requireInStock,
        returnVariantResult: false,
        confirmButtonText: confirmButtonText,
      ),
    );
  }

  static Future<SelectedVariantResult?> showForVariant(
    BuildContext context, {
    required Product product,
    String? initialSize,
    String? initialColor,
    VoidCallback? onGoToBag,
    bool addToBagOnConfirm = false,
    bool requireInStock = false,
    String? confirmButtonText,
    ValueChanged<SelectedVariantResult>? onVariantConfirmed,
  }) {
    return showModalBottomSheet<SelectedVariantResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SizePickerBottomSheet(
        product: product,
        initialSize: initialSize,
        initialColor: initialColor,
        onGoToBag: onGoToBag,
        addToBagOnConfirm: addToBagOnConfirm,
        requireInStock: requireInStock,
        returnVariantResult: true,
        confirmButtonText: confirmButtonText,
        onVariantConfirmed: onVariantConfirmed,
      ),
    );
  }

  @override
  State<SizePickerBottomSheet> createState() => _SizePickerBottomSheetState();
}

class _SizePickerBottomSheetState extends State<SizePickerBottomSheet> {
  late List<ProductColor> _colors;
  late String _selectedColor;
  late List<String> _sizes;
  late int _selectedIndex;
  late final FixedExtentScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _colors = _extractColors();
    _selectedColor = _resolveInitialColor();
    _sizes = _computeSizesForColor(_selectedColor);

    final initial = widget.initialSize;
    if (initial != null && _sizes.contains(initial)) {
      _selectedIndex = _sizes.indexOf(initial);
    } else {
      final inStock = _sizes.indexWhere(
        (size) =>
            widget.product
                .findVariant(
                  colorName: _selectedColor == 'Standard' ? '' : _selectedColor,
                  size: size,
                )
                ?.inStock ??
            false,
      );
      _selectedIndex = inStock < 0 ? 0 : inStock;
    }
    _scrollController = FixedExtentScrollController(
      initialItem: _selectedIndex,
    );
  }

  List<ProductColor> _extractColors() {
    final variants = widget.product.variants;
    if (variants.isNotEmpty) {
      final seen = <String>{};
      final list = <ProductColor>[];
      for (final v in variants) {
        if (v.colorName.isNotEmpty && seen.add(v.colorName.toLowerCase())) {
          list.add(
            ProductColor(
              name: v.colorName,
              hex: v.colorHex.isNotEmpty ? v.colorHex : '#000000',
            ),
          );
        }
      }
      if (list.isNotEmpty) return list;
    }
    return widget.product.colors;
  }

  String _resolveInitialColor() {
    final initial = widget.initialColor?.trim();
    if (initial != null &&
        initial.isNotEmpty &&
        _colors.any((c) => c.name.toLowerCase() == initial.toLowerCase())) {
      return _colors
          .firstWhere((c) => c.name.toLowerCase() == initial.toLowerCase())
          .name;
    }

    for (final v in widget.product.variants) {
      if (v.inStock && v.colorName.isNotEmpty) {
        return v.colorName;
      }
    }

    if (_colors.isNotEmpty) {
      return _colors.first.name;
    }
    return 'Standard';
  }

  List<String> _computeSizesForColor(String colorName) {
    final variants = widget.product.variants;
    if (variants.isNotEmpty) {
      final seen = <String>{};
      for (final v in variants) {
        if (v.size.isNotEmpty &&
            (colorName.isEmpty ||
                v.colorName.toLowerCase() == colorName.toLowerCase())) {
          seen.add(v.size);
        }
      }
      if (seen.isNotEmpty) {
        return seen.toList();
      }
      final allSizes = <String>{};
      for (final v in variants) {
        if (v.size.isNotEmpty) allSizes.add(v.size);
      }
      if (allSizes.isNotEmpty) {
        return allSizes.toList();
      }
    }
    return widget.product.sizes.isNotEmpty
        ? widget.product.sizes
        : ['XS', 'S', 'M', 'L', 'XL'];
  }

  ProductVariant? get _activeVariant {
    final variants = widget.product.variants;
    if (variants.isEmpty || _sizes.isEmpty) return null;
    final currentSize = _sizes[_selectedIndex.clamp(0, _sizes.length - 1)];
    for (final v in variants) {
      if (v.size.toLowerCase() == currentSize.toLowerCase() &&
          (_selectedColor == 'Standard' ||
              v.colorName.toLowerCase() == _selectedColor.toLowerCase())) {
        return v;
      }
    }
    return variants.where((v) => v.size.toLowerCase() == currentSize.toLowerCase()).firstOrNull;
  }

  void _onColorSelected(String colorName) {
    if (colorName.toLowerCase() == _selectedColor.toLowerCase()) return;
    HapticFeedback.selectionClick();
    final previousSize =
        _sizes.isNotEmpty ? _sizes[_selectedIndex.clamp(0, _sizes.length - 1)] : null;
    final nextSizes = _computeSizesForColor(colorName);
    var nextIndex = 0;
    if (previousSize != null && nextSizes.contains(previousSize)) {
      nextIndex = nextSizes.indexOf(previousSize);
    }
    setState(() {
      _selectedColor = colorName;
      _sizes = nextSizes;
      _selectedIndex = nextIndex.clamp(0, nextSizes.length - 1);
    });
    if (_scrollController.hasClients) {
      _scrollController.jumpToItem(_selectedIndex);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _handleConfirm() {
    final selectedSize = _sizes[_selectedIndex.clamp(0, _sizes.length - 1)];
    final variant = _activeVariant;
    final result = SelectedVariantResult(
      size: selectedSize,
      color: _selectedColor,
      variant: variant,
    );

    if (widget.addToBagOnConfirm) {
      if (widget.onVariantConfirmed != null) {
        widget.onVariantConfirmed!(result);
      } else if (variant != null && variant.id.isNotEmpty) {
        final deps = AppScope.of(context);
        if (deps.authController.isLoggedIn) {
          HapticFeedback.lightImpact();
          final messenger = ScaffoldMessenger.of(context);
          final title = widget.product.title;
          final onGoToBag = widget.onGoToBag;
          deps.cartController.addItem(variantId: variant.id, quantity: 1).then((
            ok,
          ) {
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? 'Added "$title" ($selectedSize) to bag'
                        : (deps.cartController.errorMessage ??
                              'Unable to add item to bag.'),
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.white,
                    ),
                  ),
                  backgroundColor: ok ? AppColors.black : AppColors.alertRed,
                  duration: const Duration(seconds: 2),
                  persist: false,
                  action: ok && onGoToBag != null
                      ? SnackBarAction(
                          label: 'GO TO BAG',
                          textColor: AppColors.white,
                          onPressed: onGoToBag,
                        )
                      : null,
                ),
              );
          });
        }
      }
    }

    widget.onSizeSelected?.call(selectedSize);
    Navigator.pop(
      context,
      widget.returnVariantResult ? result : selectedSize,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeVariant = _activeVariant;
    final isOutOfStockDisabled =
        (widget.addToBagOnConfirm || widget.requireInStock) &&
        activeVariant != null &&
        !activeVariant.inStock;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            const SheetHandle(),
            Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.center,
                  child: Text(
                    _colors.length > 1 ? 'Color & Size' : 'Size',
                    style: AppTypography.headingMedium.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                    alignment: Alignment.centerRight,
                    tooltip: 'Close',
                    icon: const Icon(
                      Icons.close,
                      size: 22,
                      color: AppColors.black,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
            if (_colors.length > 1) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: _colors.map((color) {
                  final isSel =
                      color.name.toLowerCase() == _selectedColor.toLowerCase();
                  return ChoiceChip(
                    label: Text(
                      color.name,
                      // A chip measures its label before the web font arrives.
                      overflow: TextOverflow.visible,
                      style: AppTypography.badge.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isSel ? AppColors.white : AppColors.textPrimary,
                      ),
                    ),
                    selected: isSel,
                    selectedColor: AppColors.black,
                    backgroundColor: AppColors.surfaceLight,
                    side: BorderSide(
                      color: isSel ? AppColors.black : AppColors.border,
                    ),
                    showCheckmark: false,
                    onSelected: (_) => _onColorSelected(color.name),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 20),

            SizedBox(
              height: 140,
              child: CupertinoPicker(
                itemExtent: 44,
                scrollController: _scrollController,
                selectionOverlay: Container(
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppColors.border, width: 1.2),
                      bottom: BorderSide(color: AppColors.border, width: 1.2),
                    ),
                  ),
                ),
                onSelectedItemChanged: (index) {
                  // The wheel already does this itself on iOS.
                  if (defaultTargetPlatform != TargetPlatform.iOS) {
                    HapticFeedback.selectionClick();
                  }
                  setState(() {
                    _selectedIndex = index;
                  });
                },
                children: List<Widget>.generate(_sizes.length, (idx) {
                  final size = _sizes[idx];
                  final isSelected = idx == _selectedIndex;
                  return Center(
                    child: Text(
                      size,
                      style: AppTypography.headingMedium.copyWith(
                        fontSize: 18,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: isSelected
                            ? AppColors.textPrimary
                            : AppColors.placeholder,
                      ),
                    ),
                  );
                }),
              ),
            ),

            if (activeVariant != null) ...[
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildStockLabel(activeVariant),
                  if (activeVariant.priceOverride != null)
                    Text(
                      activeVariant.priceOverride!.toCurrency(),
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 20),

            AppButton(
              text: isOutOfStockDisabled
                  ? 'OUT OF STOCK'
                  : (widget.confirmButtonText ??
                        (widget.addToBagOnConfirm
                            ? 'ADD TO BAG'
                            : 'SELECT SIZE')),
              variant: AppButtonVariant.primary,
              onPressed: isOutOfStockDisabled ? null : _handleConfirm,
            ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStockLabel(ProductVariant variant) {
    final String label;
    final Color color;
    if (!variant.inStock) {
      label = 'OUT OF STOCK';
      color = AppColors.alertRed;
    } else if (variant.stockQuantity <= 5) {
      label = 'ONLY ${variant.stockQuantity} LEFT';
      color = AppColors.terracotta;
    } else {
      label = 'IN STOCK';
      color = AppColors.success;
    }

    return Text(
      label,
      style: AppTypography.badge.copyWith(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: color,
      ),
    );
  }
}
