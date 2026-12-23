import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../widgets/app_button.dart';

class BagOrderSummary extends StatelessWidget {
  final double subtotal;
  final double shippingFee;
  final double discountAmount;
  final double total;
  final int selectedCount;
  final double? freeShippingThreshold;
  final String? pricingNote;
  final VoidCallback onCheckout;

  const BagOrderSummary({
    super.key,
    required this.subtotal,
    required this.shippingFee,
    required this.discountAmount,
    required this.total,
    required this.selectedCount,
    this.freeShippingThreshold,
    this.pricingNote,
    required this.onCheckout,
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
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subtotal >= threshold
                      ? 'You unlocked FREE standard shipping!'
                      : 'Add ${(threshold - subtotal).toCurrency()} more for FREE shipping',
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: subtotal >= threshold
                        ? const Color(0xFF2E7D32)
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: (subtotal / threshold).clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      subtotal >= threshold
                          ? const Color(0xFF2E7D32)
                          : AppColors.black,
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
          valueColor: isFreeShipping ? const Color(0xFF2E7D32) : null,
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
        const SizedBox(height: 28),
        AppButton(
          text: selectedCount > 0
              ? 'PROCEED TO CHECKOUT • ${total.toCurrency()}'
              : 'SELECT ITEMS TO CHECKOUT',
          variant: selectedCount > 0
              ? AppButtonVariant.primary
              : AppButtonVariant.secondary,
          onPressed: selectedCount > 0
              ? onCheckout
              : () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Please select at least one item to proceed.',
                      ),
                      backgroundColor: AppColors.black,
                    ),
                  );
                },
        ),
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
          style: isTotal
              ? AppTypography.headingSmall.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                )
              : AppTypography.bodySmall.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color:
                      valueColor ??
                      (isDiscount ? AppColors.alertRed : AppColors.textPrimary),
                ),
        ),
      ],
    );
  }
}
