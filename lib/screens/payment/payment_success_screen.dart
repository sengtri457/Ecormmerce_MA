import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/date_helper.dart';
import '../../models/checkout_models.dart';
import '../../models/payment_models.dart';
import '../../widgets/app_button.dart';
import '../main_nav_screen.dart';
import '../orders/order_detail_screen.dart';
import '../orders/widgets/order_overview.dart';

class PaymentSuccessScreen extends StatelessWidget {
  final CheckoutOrder order;
  final KhqrPayment payment;
  final VoidCallback? onViewOrderDetails;
  final VoidCallback? onContinueShopping;

  const PaymentSuccessScreen({
    super.key,
    required this.order,
    required this.payment,
    this.onViewOrderDetails,
    this.onContinueShopping,
  });

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).storefrontController.settings;
    final orderNumber = payment.orderNumber.isNotEmpty
        ? payment.orderNumber
        : order.orderNumber;
    final shipDate = order.estimatedShipDate;
    final refundSummary = settings.refundPolicySummary;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: const Text('Order confirmed'),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OrderConfirmationHeader(
                title: 'Payment successful',
                message:
                    'Thank you for shopping with ${settings.storeName}. Your Bakong KHQR payment has been verified.',
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _detailRow('Order number', orderNumber),
                    const SizedBox(height: 10),
                    _detailRow(
                      'Total paid',
                      '${payment.amount.toCurrency()} ${payment.currency}',
                      emphasize: true,
                    ),
                    if (payment.providerTransactionId != null &&
                        payment.providerTransactionId!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _detailRow(
                        'Reference ID',
                        payment.providerTransactionId!,
                      ),
                    ],
                    if (shipDate != null && shipDate.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(color: AppColors.border, height: 1),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                            color: AppColors.black,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Estimated ship date: ${DateHelper.formatIso(shipDate)}',
                              style: AppTypography.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Refund policy', style: AppTypography.headingMedium),
                    const SizedBox(height: 6),
                    Text(
                      refundSummary,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    if (order.refundWindowDays != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Refund eligibility window: ${order.refundWindowDays} days from payment confirmation.',
                        style: AppTypography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 28),
              AppButton(
                text: 'View order details',
                onPressed: () {
                  if (onViewOrderDetails != null) {
                    onViewOrderDetails!();
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OrderDetailScreen(
                          orderId: order.orderId,
                          initialOrder: order,
                        ),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              AppButton.outlined(
                text: 'Continue shopping',
                onPressed: () {
                  if (onContinueShopping != null) {
                    onContinueShopping!();
                  } else {
                    MainNavScreen.goHome(context);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool emphasize = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: emphasize
                ? AppTypography.headingMedium
                : AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
          ),
        ),
      ],
    );
  }
}
