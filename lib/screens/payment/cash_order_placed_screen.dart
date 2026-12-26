import 'package:flutter/material.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/checkout_models.dart';
import '../../widgets/app_button.dart';
import '../../widgets/cash_due_slip.dart';
import '../orders/order_detail_screen.dart';

class CashOrderPlacedScreen extends StatelessWidget {
  final CheckoutOrder order;

  const CashOrderPlacedScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final shipDate = order.estimatedShipDate ?? '';
    final address = order.shippingAddress;
    final recipient = [
      address?.recipientName.trim() ?? '',
      address?.recipientPhone.trim() ?? '',
    ].where((s) => s.isNotEmpty).join(', ');
    final note = AppTypography.bodyMedium;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: true,
        title: Text(
          'ORDER PLACED',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.8,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pay when it arrives', style: AppTypography.displayMedium),
              const SizedBox(height: 6),
              Text(
                'Nothing to pay now. Have the cash ready for the courier.',
                style: note,
              ),
              const SizedBox(height: 20),
              CashDueSlip(
                amount: order.totalAmount,
                currency: order.currency,
                exchangeRate: order.exchangeRate,
                orderNumber: order.orderNumber,
              ),
              const SizedBox(height: 28),
              Text('What happens next', style: AppTypography.headingSmall),
              const SizedBox(height: 14),
              _step(1, 'We pack your order', [
                if (shipDate.isNotEmpty) 'Estimated ship date: $shipDate',
              ]),
              _step(2, 'The courier brings it to you', [
                if (recipient.isNotEmpty) recipient,
                if (address != null && address.formattedAddress.isNotEmpty)
                  address.formattedAddress,
              ]),
              _step(3, 'You pay in cash', [
                'Hand over ${order.totalAmount.toCurrency()} when it arrives.',
              ]),
              const SizedBox(height: 8),
              Text(
                'You can cancel from the order details while we are still preparing it.',
                style: note,
              ),
              const SizedBox(height: 24),
              AppButton(
                text: 'VIEW ORDER DETAILS',
                // Replaced, because the order can be cancelled from its details.
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderDetailScreen(
                      orderId: order.orderId,
                      initialOrder: order,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AppButton.outlined(
                text: 'CONTINUE SHOPPING',
                onPressed: () =>
                    Navigator.popUntil(context, (route) => route.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(int number, String title, List<String> lines) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Text('$number', style: AppTypography.headingSmall),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.headingSmall),
                for (final line in lines) ...[
                  const SizedBox(height: 2),
                  Text(line, style: AppTypography.bodyMedium),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
