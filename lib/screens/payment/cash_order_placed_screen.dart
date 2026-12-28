import 'package:flutter/material.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/date_helper.dart';
import '../../models/checkout_models.dart';
import '../../models/order_models.dart';
import '../../widgets/app_button.dart';
import '../../widgets/sticky_bottom_bar.dart';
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
          const OrderConfirmationHeader(
            title: 'Pay when it arrives',
            message: 'Nothing to pay now. Have the cash ready for the courier.',
          ),
          OrderSection(
            children: [
              OrderInfoRow('Order number', detail.orderNumber),
              if (detail.hasVisibleEstimatedShipDate)
                OrderInfoRow(
                  'Estimated ship date',
                  DateHelper.formatIso(detail.estimatedShipDate),
                ),
            ],
          ),
          if (detail.items.isNotEmpty) OrderItemsSection(order: detail),
          OrderPaymentSection(order: detail),
          if (address != null) OrderAddressSection(address: address),
        ],
      ),
      bottomNavigationBar: StickyBottomBar(
        children: [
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
          const SizedBox(height: 4),
          TextButton(
            onPressed: () =>
                Navigator.popUntil(context, (route) => route.isFirst),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            child: Text(
              'CONTINUE SHOPPING',
              style: AppTypography.button.copyWith(color: AppColors.black),
            ),
          ),
        ],
      ),
    );
  }
}
