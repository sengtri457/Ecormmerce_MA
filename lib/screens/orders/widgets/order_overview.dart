import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../models/checkout_models.dart';
import '../../../models/order_models.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_image.dart';

/// The scrolling column shared by the order screens. It stops growing on wide
/// windows, where full-width rows are hard to read across.
class OrderPageBody extends StatelessWidget {
  final List<Widget> children;

  const OrderPageBody({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// How far the parcel is. Shows nothing for an order that is not on its way to
/// anyone: unpaid, cancelled or refunded.
class OrderProgressBar extends StatelessWidget {
  final OrderStatus status;

  const OrderProgressBar({super.key, required this.status});

  static const _steps = ['Placed', 'Packed', 'Shipped', 'Delivered'];

  static int stepsDone(OrderStatus status) => switch (status) {
    OrderStatus.paid || OrderStatus.processing => 1,
    OrderStatus.readyForPickup => 2,
    OrderStatus.dispatched || OrderStatus.outForDelivery => 3,
    OrderStatus.delivered => 4,
    OrderStatus.paymentPending ||
    OrderStatus.cancelled ||
    OrderStatus.refunded => 0,
  };

  @override
  Widget build(BuildContext context) {
    final done = stepsDone(status);
    if (done == 0) return const SizedBox.shrink();

    return Semantics(
      label: 'Step $done of ${_steps.length}: ${_steps[done - 1]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (final (index, step) in _steps.indexed) ...[
            if (index > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: index < done
                          ? AppColors.black
                          : AppColors.borderDark,
                      borderRadius: BorderRadius.circular(AppRadius.micro),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      step,
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: index == done - 1
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: index < done
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What the order costs, how it is paid and what is in it. The amount is
/// stated once, first, so a shopper paying the courier finds it at a glance.
class OrderReceiptCard extends StatelessWidget {
  final OrderDetail order;
  final void Function(CheckoutItemSnapshot item)? onOpenItem;
  final void Function(CheckoutItemSnapshot item)? onReviewItem;

  const OrderReceiptCard({
    super.key,
    required this.order,
    this.onOpenItem,
    this.onReviewItem,
  });

  String get _amountLabel {
    final method = paymentMethodLabel(order.paymentMethod);
    return switch (order.status) {
      OrderStatus.cancelled || OrderStatus.refunded => 'Total',
      OrderStatus.paymentPending => 'To pay with $method',
      _ when order.isCashDue => 'To pay in cash',
      _ when order.isCashOnDelivery => 'Paid in cash',
      _ => 'Paid with $method',
    };
  }

  String _money(double amount) => order.currency == 'USD'
      ? amount.toCurrency()
      : '${amount.toCurrency()} ${order.currency}';

  @override
  Widget build(BuildContext context) {
    final riel = order.isCashDue
        ? CurrencyHelper.formatRiel(
            order.totalAmount,
            order.exchangeRate,
            currency: order.currency,
          )
        : null;
    final transactionId = order.paymentTransactionId ?? '';

    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // The amount moves below its label when both do not fit.
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        children: [
                          Text(
                            _amountLabel,
                            style: AppTypography.headingMedium,
                          ),
                          Text(
                            _money(order.totalAmount),
                            style: AppTypography.price(fontSize: 22),
                          ),
                        ],
                      ),
                      if (riel != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'About $riel',
                          textAlign: TextAlign.right,
                          style: AppTypography.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (order.subtotal != order.totalAmount) ...[
                  _row('Subtotal', _money(order.subtotal)),
                  const SizedBox(height: 6),
                ],
                _row(
                  'Shipping',
                  order.shippingFee <= 0 ? 'Free' : _money(order.shippingFee),
                ),
                if (order.discountAmount > 0) ...[
                  const SizedBox(height: 6),
                  _row('Discount', '-${_money(order.discountAmount)}'),
                ],
                // For cash it only repeats the order number.
                if (!order.isCashOnDelivery && transactionId.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  _row('Transaction ID', transactionId),
                ],
              ],
            ),
          ),
          for (final item in order.items) ...[
            const Divider(height: 1, color: AppColors.border),
            _item(item),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTypography.bodySmall.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _item(CheckoutItemSnapshot item) {
    final canOpen = item.productId > 0;
    final details = [
      if (item.colorName.isNotEmpty) item.colorName,
      if (item.size.isNotEmpty) 'Size ${item.size}',
      'Qty ${item.quantity}',
    ].join(', ');

    return InkWell(
      onTap: canOpen && onOpenItem != null ? () => onOpenItem!(item) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: SizedBox(
                    width: 56,
                    height: 72,
                    child: AppImage(
                      imagePath: item.imageUrl ?? '',
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: AppTypography.headingSmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(details, style: AppTypography.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _money(item.lineTotal),
                  style: AppTypography.price(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (canOpen &&
                onReviewItem != null &&
                order.status == OrderStatus.delivered) ...[
              const SizedBox(height: 12),
              AppButton.outlined(
                text: 'WRITE A REVIEW',
                height: 44,
                onPressed: () => onReviewItem!(item),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A heading with plain text below it, for what a shopper reads once.
class OrderSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const OrderSection({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.headingMedium),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class OrderAddressSection extends StatelessWidget {
  final ShippingAddressSnapshot address;

  const OrderAddressSection({super.key, required this.address});

  @override
  Widget build(BuildContext context) {
    final recipient = [
      address.recipientName.trim(),
      address.recipientPhone.trim(),
    ].where((s) => s.isNotEmpty).join(', ');

    return OrderSection(
      title: 'Delivery address',
      children: [
        if (recipient.isNotEmpty)
          Text(
            recipient,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        if (address.formattedAddress.isNotEmpty)
          Text(address.formattedAddress, style: AppTypography.bodyMedium),
      ],
    );
  }
}
