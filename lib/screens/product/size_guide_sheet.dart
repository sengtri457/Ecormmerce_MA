import 'package:flutter/material.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../widgets/app_button.dart';
import '../../widgets/sheet_handle.dart';

class SizeGuideSheet extends StatelessWidget {
  const SizeGuideSheet({super.key});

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
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SheetHandle(),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Size & fit guide',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.headingMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Measurements are in inches, with centimeters below. Garments are tailored with modern relaxed proportions.',
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: 20),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 70,
                      constraints: const BoxConstraints(minHeight: 120),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          const Icon(
                            Icons.accessibility_new,
                            size: 40,
                            color: AppColors.textSecondary,
                          ),
                          Text(
                            'Chest',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.terracotta,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Waist',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.terracotta,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Hips',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.terracotta,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _measurePoint(
                            '1. Chest / Bust',
                            'Measure around the fullest part of your chest.',
                          ),
                          const SizedBox(height: 8),
                          _measurePoint(
                            '2. Natural Waist',
                            'Measure around the narrowest part of your torso.',
                          ),
                          const SizedBox(height: 8),
                          _measurePoint(
                            '3. Hips',
                            'Measure around the fullest point of your hips.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Table(
                border: TableBorder.all(color: AppColors.border, width: 1),
                // Leaves more room for the measurements.
                columnWidths: const {0: FlexColumnWidth(0.8)},
                defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                children: [
                  TableRow(
                    decoration: const BoxDecoration(
                      color: AppColors.surfaceLight,
                    ),
                    children: [
                      _headerCell('Size'),
                      _headerCell('Chest'),
                      _headerCell('Waist'),
                      _headerCell('Hips'),
                    ],
                  ),
                  _dataRow('S (36)', (36, 38), (28, 30), (36, 38)),
                  _dataRow('M (38)', (39, 41), (31, 33), (39, 41)),
                  _dataRow('L (40)', (42, 44), (34, 36), (42, 44)),
                  _dataRow('XL (42)', (45, 47), (37, 39), (45, 47)),
                  _dataRow('XXL (44)', (48, 50), (40, 42), (48, 50)),
                ],
              ),
              const SizedBox(height: 28),
              AppButton(
                text: 'Got it',
                variant: AppButtonVariant.primary,
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _measurePoint(String title, String desc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
        Text(desc, style: AppTypography.bodySmall),
      ],
    );
  }

  Widget _headerCell(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.bodySmall.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }

  /// Measurements are (from, to) in inches.
  TableRow _dataRow(
    String size,
    (int, int) chest,
    (int, int) waist,
    (int, int) hips,
  ) {
    return TableRow(
      children: [
        _cell(size, isBold: true),
        _measureCell(chest),
        _measureCell(waist),
        _measureCell(hips),
      ],
    );
  }

  Widget _measureCell((int, int) inches) {
    final (from, to) = inches;
    int cm(int inch) => (inch * 2.54).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Column(
        children: [
          Text(
            '$from - $to"',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            '${cm(from)} - ${cm(to)} cm',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _cell(String text, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppTypography.bodySmall.copyWith(
          color: AppColors.textPrimary,
          fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
    );
  }
}
