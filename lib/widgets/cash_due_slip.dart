import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';
import '../helpers/currency_helper.dart';

/// The amount a shopper has to hand to the courier for a cash order.
class CashDueSlip extends StatelessWidget {
  final double amount;
  final String currency;
  final double? exchangeRate;
  final String orderNumber;

  const CashDueSlip({
    super.key,
    required this.amount,
    required this.currency,
    this.exchangeRate,
    required this.orderNumber,
  });

  @override
  Widget build(BuildContext context) {
    final riel = CurrencyHelper.formatRiel(
      amount,
      exchangeRate,
      currency: currency,
    );
    final body = AppTypography.bodyMedium.copyWith(color: AppColors.white);

    return MergeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.black,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Cash to have ready', style: body),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                currency == 'USD'
                    ? amount.toCurrency()
                    : '${amount.toCurrency()} $currency',
                style: AppTypography.displayLarge.copyWith(
                  fontSize: 44,
                  color: AppColors.white,
                ),
              ),
            ),
            if (riel != null) ...[
              const SizedBox(height: 4),
              Text('About $riel', style: body),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(
                height: 1,
                color: AppColors.white.withValues(alpha: 0.24),
              ),
            ),
            Text(
              'Order $orderNumber',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
