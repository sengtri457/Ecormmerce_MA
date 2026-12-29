import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../models/checkout_models.dart';
import '../../../models/order_models.dart';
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

/// The check mark, title and sentence at the top of a confirmation screen.
class OrderConfirmationHeader extends StatelessWidget {
  final String title;
  final String message;

  const OrderConfirmationHeader({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.success,
            child: Icon(Icons.check_rounded, color: AppColors.white, size: 32),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMedium,
          ),
        ],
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
          for (final (index, step) in _steps.indexed)
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      _line(shown: index > 0, isDone: index < done),
                      _dot(isDone: index < done),
                      _line(
                        shown: index < _steps.length - 1,
                        isDone: index + 1 < done,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      step,
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: index == done - 1
                            ? FontWeight.w600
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
      ),
    );
  }

  Widget _line({required bool shown, required bool isDone}) => Expanded(
    child: SizedBox(
      height: 2,
      child: !shown
          ? null
          : ColoredBox(color: isDone ? AppColors.black : AppColors.borderDark),
    ),
  );

  Widget _dot({required bool isDone}) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: isDone ? AppColors.black : null,
      shape: BoxShape.circle,
      border: isDone ? null : Border.all(color: AppColors.borderDark, width: 2),
    ),
    child: isDone
        ? const Icon(Icons.check_rounded, size: 14, color: AppColors.white)
        : null,
  );
}

/// One block of an order page: a thin line, a heading and its content.
class OrderSection extends StatelessWidget {
  final String? title;
  final List<Widget> children;

  const OrderSection({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Divider(height: 1, color: AppColors.border),
        ),
        if (title != null) ...[
          Text(title!, style: AppTypography.headingMedium),
          const SizedBox(height: 12),
        ],
        ...children,
      ],
    );
  }
}

/// An [OrderSection] the shopper opens, for what they rarely need.
class OrderExpandableSection extends StatelessWidget {
  final String title;
  final bool initiallyExpanded;
  final List<Widget> children;

  const OrderExpandableSection({
    super.key,
    required this.title,
    this.initiallyExpanded = false,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 1, color: AppColors.border),
        ExpansionTile(
          // The order loads after the first frame, and only a new tile reads
          // initiallyExpanded again.
          key: ValueKey(initiallyExpanded),
          title: Text(title, style: AppTypography.headingMedium),
          initiallyExpanded: initiallyExpanded,
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 20),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.black,
          collapsedIconColor: AppColors.black,
          children: children,
        ),
      ],
    );
  }
}

/// A label on the left and its value on the right.
class OrderInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const OrderInfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      // A long value moves below its label instead of breaking in the middle.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        children: [
          Text(label, style: AppTypography.bodyMedium),
          Text(
            value,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// "$84.50", or "$82.00" so that a column of amounts lines up.
String orderMoney(double amount, String currency) => currency == 'USD'
    ? '\$${amount.toStringAsFixed(2)}'
    : '${amount.toStringAsFixed(2)} $currency';

class OrderItemsSection extends StatelessWidget {
  final OrderDetail order;
  final void Function(CheckoutItemSnapshot item)? onOpenItem;
  final void Function(CheckoutItemSnapshot item)? onReviewItem;

  const OrderItemsSection({
    super.key,
    required this.order,
    this.onOpenItem,
    this.onReviewItem,
  });

  @override
  Widget build(BuildContext context) {
    final count = order.items.fold(0, (sum, item) => sum + item.quantity);
    return OrderSection(
      title: count == 1 ? '1 item' : '$count items',
      children: [
        for (final (index, item) in order.items.indexed) ...[
          if (index > 0) const SizedBox(height: 16),
          _item(item),
        ],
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
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: SizedBox(
              width: 72,
              height: 92,
              child: AppImage(
                imagePath: item.imageUrl ?? '',
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(details, style: AppTypography.bodySmall),
                const SizedBox(height: 6),
                Text(
                  orderMoney(item.lineTotal, order.currency),
                  style: AppTypography.price(fontWeight: FontWeight.w400),
                ),
                if (canOpen &&
                    onReviewItem != null &&
                    order.status == OrderStatus.delivered)
                  TextButton(
                    onPressed: () => onReviewItem!(item),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 44),
                    ),
                    child: Text(
                      'WRITE A REVIEW',
                      style: AppTypography.button.copyWith(
                        color: AppColors.black,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the order costs and how it is paid. The total appears here only.
class OrderPaymentSection extends StatelessWidget {
  final OrderDetail order;

  const OrderPaymentSection({super.key, required this.order});

  String get _totalLabel {
    final method = paymentMethodLabel(order.paymentMethod);
    return switch (order.status) {
      OrderStatus.cancelled || OrderStatus.refunded => 'Total',
      OrderStatus.paymentPending => 'To pay with $method',
      _ when order.isCashDue => 'To pay in cash',
      _ when order.isCashOnDelivery => 'Paid in cash',
      _ => 'Paid with $method',
    };
  }

  @override
  Widget build(BuildContext context) {
    final riel = order.isCashDue
        ? CurrencyHelper.formatRiel(
            order.totalAmount,
            order.exchangeRate,
            currency: order.currency,
          )
        : null;

    return OrderSection(
      title: 'Payment',
      children: [
        if (order.subtotal != order.totalAmount)
          OrderInfoRow('Subtotal', orderMoney(order.subtotal, order.currency)),
        OrderInfoRow(
          'Shipping',
          order.shippingFee <= 0
              ? 'Free'
              : orderMoney(order.shippingFee, order.currency),
        ),
        if (order.discountAmount > 0)
          OrderInfoRow(
            'Discount',
            '-${orderMoney(order.discountAmount, order.currency)}',
          ),
        const SizedBox(height: 4),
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
                  Text(_totalLabel, style: AppTypography.headingMedium),
                  Text(
                    orderMoney(order.totalAmount, order.currency),
                    style: AppTypography.price(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (riel != null) ...[
                const SizedBox(height: 2),
                Text(
                  'About $riel',
                  textAlign: TextAlign.right,
                  style: AppTypography.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ],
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
