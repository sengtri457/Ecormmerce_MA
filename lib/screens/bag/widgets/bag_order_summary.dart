import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';

class BagOrderSummary extends StatelessWidget {
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double total;
  final double? freeShippingThreshold;
  final String? pricingNote;

  const BagOrderSummary({
    super.key,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.total,
    this.freeShippingThreshold,
    this.pricingNote,
  });

  @override
  Widget build(BuildContext context) {
    final threshold = freeShippingThreshold;
    final showThreshold = threshold != null && threshold > 0 && subtotal > 0;
    final isFreeShipping = subtotal > 0 && shippingFee == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showThreshold) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (subtotal >= threshold) ...[
                      const Icon(
                        Icons.check_circle,
                        size: 16,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      child: Text(
                        subtotal >= threshold
                            ? 'You unlocked FREE standard shipping!'
                            : 'Add ${(threshold - subtotal).toCurrency()} more for FREE shipping',
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: subtotal >= threshold
                              ? AppColors.success
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: (subtotal / threshold).clamp(0.0, 1.0)),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 350),
                    curve: Curves.easeOut,
                    builder: (context, value, _) => LinearProgressIndicator(
                      value: value,
                      minHeight: 4,
                      backgroundColor: AppColors.border,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        subtotal >= threshold
                            ? AppColors.success
                            : AppColors.black,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        _priceRow('Sub-Total', subtotal.toCurrency()),
        const SizedBox(height: 10),
        _priceRow(
          'Delivery Fee',
          isFreeShipping ? 'FREE' : shippingFee.toCurrency(),
          valueColor: isFreeShipping ? AppColors.success : null,
        ),
        const SizedBox(height: 10),
        _priceRow(
          'Discount',
          discountAmount.toDiscountCurrency(),
          isDiscount: true,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Divider(color: AppColors.border, height: 1),
        ),
        _priceRow('Total Cost', total.toCurrency(), isTotal: true),
        if (pricingNote != null && pricingNote!.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            pricingNote!,
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 11,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _priceRow(
    String label,
    String value, {
    bool isDiscount = false,
    bool isTotal = false,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isTotal
                ? AppTypography.headingSmall.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  )
                : AppTypography.bodySmall.copyWith(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: AppTypography.price(
            fontSize: isTotal ? 18 : 13,
            color:
                valueColor ??
                (isDiscount ? AppColors.saleRed : AppColors.textPrimary),
          ),
        ),
      ],
    );
  }
}
