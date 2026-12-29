import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/date_helper.dart';
import '../../models/order_models.dart';
import '../../services/image_saver.dart';
import '../../widgets/app_button.dart';
import '../../widgets/sticky_bottom_bar.dart';
import 'widgets/order_overview.dart';

/// Proof of payment for an order where [OrderDetail.hasReceipt] is true.
class ReceiptScreen extends StatefulWidget {
  final OrderDetail order;
  final Future<bool> Function(Uint8List bytes, {required String name})
  onSaveImage;

  const ReceiptScreen({
    super.key,
    required this.order,
    this.onSaveImage = savePng,
  });

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final _receiptKey = GlobalKey();
  bool _isSaving = false;

  Future<void> _save() async {
    setState(() => _isSaving = true);
    var saved = false;
    try {
      saved = await widget.onSaveImage(
        await capturePng(_receiptKey),
        name: 'receipt-${widget.order.orderNumber}',
      );
    } catch (e) {
      debugPrint('Saving the receipt failed: $e');
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'Receipt saved as an image.'
                : 'Unable to save the image. Allow access to your photos, or take a screenshot.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: saved ? AppColors.black : AppColors.alertRed,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final settings = AppScope.of(context).storefrontController.settings;
    final paidOn = DateHelper.format(order.paidAt);
    final transactionId = order.paymentTransactionId ?? '';
    final customer = order.shippingAddress?.recipientName.trim() ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppColors.black,
            size: 18,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'RECEIPT',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: OrderPageBody(
        children: [
          RepaintBoundary(
            key: _receiptKey,
            child: Container(
              color: AppColors.white,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(settings.storeName, style: AppTypography.titleLarge),
                  const SizedBox(height: 4),
                  Text(settings.supportEmail, style: AppTypography.bodySmall),
                  Text(settings.supportPhone, style: AppTypography.bodySmall),
                  OrderSection(
                    title: order.status == OrderStatus.refunded
                        ? 'Receipt (refunded)'
                        : 'Receipt',
                    children: [
                      OrderInfoRow('Order number', order.orderNumber),
                      if (paidOn.isNotEmpty) OrderInfoRow('Paid on', paidOn),
                      OrderInfoRow(
                        'Paid with',
                        paymentMethodLabel(order.paymentMethod),
                      ),
                      // For cash it only repeats the order number.
                      if (!order.isCashOnDelivery && transactionId.isNotEmpty)
                        OrderInfoRow('Transaction ID', transactionId),
                      if (customer.isNotEmpty)
                        OrderInfoRow('Customer', customer),
                    ],
                  ),
                  OrderSection(
                    title: 'Items',
                    children: [
                      for (final item in order.items)
                        OrderInfoRow(
                          [
                            '${item.quantity} x ${item.title}',
                            if (item.colorName.isNotEmpty) item.colorName,
                            if (item.size.isNotEmpty) 'Size ${item.size}',
                          ].join(', '),
                          orderMoney(item.lineTotal, order.currency),
                        ),
                    ],
                  ),
                  OrderPaymentSection(order: order),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: StickyBottomBar(
        children: [
          AppButton(
            text: 'SAVE AS IMAGE',
            isLoading: _isSaving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
