import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/store_policy_copy.dart';
import '../../../models/product.dart';
import '../../../models/storefront_models.dart';

/// Expansion accordion sections (Details, Size & Fit, Delivery & Returns).
class ProductAccordionSection extends StatelessWidget {
  final Product product;
  final PublicStoreSettings settings;
  final VoidCallback onOpenSizeGuide;
  final VoidCallback onContactSupport;

  const ProductAccordionSection({
    super.key,
    required this.product,
    required this.settings,
    required this.onOpenSizeGuide,
    required this.onContactSupport,
  });

  @override
  Widget build(BuildContext context) {
    final details = [
      if (product.material.isNotEmpty) '• Material: ${product.material}',
      if (product.care.isNotEmpty) '• Care: ${product.care}',
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  size: 18,
                  color: AppColors.textPrimary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Delivery: ${settings.shippingSummary}. ${settings.refundPolicySummary}',
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        if (details.isNotEmpty)
          _buildAccordionItem(
            context,
            title: 'THE DETAIL',
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                for (final detail in details)
                  Text(detail, style: AppTypography.bodySmall),
              ],
            ),
          ),

        _buildAccordionItem(
          context,
          title: 'SIZE & FIT',
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: onOpenSizeGuide,
                child: Text(
                  'View size guide →',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.black,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),

        _buildAccordionItem(
          context,
          title: 'DELIVERY & RETURNS',
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '• Delivery: ${settings.shippingSummary}.',
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '• ${settings.refundPolicySummary}',
                style: AppTypography.bodySmall,
              ),
            ],
          ),
        ),

        _buildAccordionItem(
          context,
          title: 'CUSTOMER CARE',
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ask us about sizing, styling or your order.',
                style: AppTypography.bodySmall.copyWith(height: 1.4),
              ),
              const SizedBox(height: AppSpacing.sm),
              GestureDetector(
                onTap: onContactSupport,
                child: Text(
                  'Contact Client Advisors →',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.black,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAccordionItem(
    BuildContext context, {
    required String title,
    required Widget content,
  }) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: AppColors.border, width: 0.8),
          ),
        ),
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            title,
            style: AppTypography.headingSmall.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: AppColors.black,
            ),
          ),
          iconColor: AppColors.black,
          collapsedIconColor: AppColors.black,
          childrenPadding: const EdgeInsets.only(bottom: AppSpacing.md),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [content],
        ),
      ),
    );
  }
}
