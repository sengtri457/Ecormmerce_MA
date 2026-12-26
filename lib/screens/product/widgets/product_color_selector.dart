import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/color_extensions.dart';
import '../../../models/product.dart';
import '../../../widgets/min_tap_area.dart';

class ProductColorSelector extends StatelessWidget {
  final List<ProductColor> colors;
  final String selectedColor;
  final ValueChanged<String> onColorSelected;

  const ProductColorSelector({
    super.key,
    required this.colors,
    required this.selectedColor,
    required this.onColorSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (colors.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg - 4,
        AppSpacing.lg,
        AppSpacing.lg - 4,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'COLOR: ${selectedColor.toUpperCase()}',
              style: AppTypography.formLabel.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 2,
            children: colors.map((c) {
              final isSelected = selectedColor == c.name;
              return Semantics(
                label: c.name,
                button: true,
                selected: isSelected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onColorSelected(c.name);
                  },
                  child: MinTapArea(
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? AppColors.black
                              : Colors.transparent,
                          width: 1.8,
                        ),
                      ),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.hex.toColor(),
                          border: Border.all(color: AppColors.placeholder),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
