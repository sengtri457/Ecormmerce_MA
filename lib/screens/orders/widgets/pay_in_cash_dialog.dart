import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_typography.dart';
import 'order_overview.dart';

/// True when the shopper wants to pay the courier instead of the QR.
Future<bool> confirmPayInCash(
  BuildContext context, {
  required String orderNumber,
  required double amount,
  required String currency,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Pay in cash instead?', style: AppTypography.headingMedium),
      content: SingleChildScrollView(
        child: Text(
          'You pay the courier ${orderMoney(amount, currency)} when order $orderNumber arrives. The QR code is no longer needed, so do not pay it, even if you saved it.',
          style: AppTypography.bodySmall,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(
            'Keep QR payment',
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'Pay in cash',
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
