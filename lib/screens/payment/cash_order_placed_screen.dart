import 'package:flutter/material.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/date_helper.dart';
import '../../models/checkout_models.dart';
import '../../models/order_models.dart';
import '../../widgets/app_button.dart';
import '../orders/order_detail_screen.dart';
import '../orders/widgets/order_overview.dart';

class CashOrderPlacedScreen extends StatelessWidget {
  final CheckoutOrder order;

  const CashOrderPlacedScreen({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    final detail = OrderDetail.fromCheckoutOrder(order);
    final address = detail.shippingAddress;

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
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: OrderPageBody(
        children: [
          Text('Pay when it arrives', style: AppTypography.displayMedium),
          const SizedBox(height: 6),
          Text(
            'Nothing to pay now. Have the cash ready for the courier.',
            style: AppTypography.bodyMedium,
          ),
          if (detail.hasVisibleEstimatedShipDate)
            Text(
              'Estimated ship date: ${DateHelper.formatIso(detail.estimatedShipDate)}',
              style: AppTypography.bodyMedium,
            ),
          const SizedBox(height: 4),
          Text('Order ${detail.orderNumber}', style: AppTypography.bodySmall),
          const SizedBox(height: 20),
          OrderProgressBar(status: detail.status),
          const SizedBox(height: 24),
          OrderReceiptCard(order: detail),
          if (address != null) OrderAddressSection(address: address),
          const SizedBox(height: 28),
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
          const SizedBox(height: 16),
          Text(
            'You can cancel from the order details while we are still preparing it.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall,
          ),
        ],
      ),
    );
  }
}
