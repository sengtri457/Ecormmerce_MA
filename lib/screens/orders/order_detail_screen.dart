import 'package:flutter/material.dart';
import '../../controllers/order_controller.dart';
import '../../controllers/refund_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/store_policy_copy.dart';
import '../../models/checkout_models.dart';
import '../../models/order_models.dart';
import '../../models/refund_models.dart';
import '../../repositories/order_repository.dart';
import '../../repositories/refund_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/cash_due_slip.dart';
import '../../widgets/app_image.dart';
import '../payment/khqr_payment_screen.dart';
import '../product/product_detail_screen.dart';
import '../refunds/refund_request_screen.dart';
import 'widgets/cancel_order_dialog.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  final CheckoutOrder? initialOrder;
  final DateTime Function()? clock;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
    this.clock,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  OrderController? _orderController;
  RefundController? _refundController;
  bool _didInit = false;
  bool _didMutate = false;
  bool _canFetchOrders = false;
  bool _canFetchRefunds = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    _orderController = deps.createOrderController();
    _refundController = deps.createRefundController();

    if (widget.initialOrder != null) {
      _orderController!.seedSelectedOrder(
        OrderDetail.fromCheckoutOrder(widget.initialOrder!),
      );
    }

    _canFetchOrders =
        deps.orderRepository is! RemoteOrderRepository ||
        deps.config.hasSupabaseConfig;
    _canFetchRefunds =
        deps.refundRepository is! RemoteRefundRepository ||
        deps.config.hasSupabaseConfig;

    if (widget.orderId.isNotEmpty && (_canFetchOrders || _canFetchRefunds)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _refreshAll();
      });
    }
  }

  @override
  void dispose() {
    _orderController?.dispose();
    _refundController?.dispose();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    final futures = <Future<dynamic>>[];
    if (_canFetchOrders) {
      futures.add(_orderController!.loadOrderDetail(widget.orderId));
    }
    if (_canFetchRefunds) {
      futures.add(_refundController!.loadOrderRefund(widget.orderId));
    }
    await Future.wait(futures);
  }

  Future<void> _openPayNow(OrderDetail detail) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => KhqrPaymentScreen(order: detail.toCheckoutOrder()),
      ),
    );
    if (!mounted) return;
    _didMutate = true;
    await _refreshAll();
  }

  void _openProduct(CheckoutItemSnapshot item, {bool openReview = false}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          product: item.toProduct(),
          openReview: openReview,
        ),
      ),
    );
  }

  Future<void> _openRefundScreen(
    OrderDetail detail, {
    RefundModel? initialRefund,
  }) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RefundRequestScreen(
          order: detail,
          initialRefund: initialRefund,
          clock: widget.clock,
        ),
      ),
    );
    if (result == true && mounted) {
      _didMutate = true;
      await _refreshAll();
    }
  }

  Future<void> _confirmCancelOrder(OrderDetail detail) async {
    final confirmedNote = await showDialog<String?>(
      context: context,
      builder: (_) => CancelOrderDialog(
        orderNumber: detail.orderNumber,
        isCashOnDelivery: detail.isCashOnDelivery,
      ),
    );

    if (confirmedNote == null || !mounted) return;
    final authController = AppScope.of(context).authController;
    final config = AppScope.of(context).config;
    final messenger = ScaffoldMessenger.of(context);

    final updated = await _orderController!.cancelOrder(
      detail.orderId,
      note: confirmedNote.isEmpty ? null : confirmedNote,
    );
    if (!mounted) return;

    if (updated != null) {
      _didMutate = true;
      if (authController.isLoggedIn && config.hasSupabaseConfig) {
        authController.refreshProfile();
      }
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Order cancelled.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.black,
          ),
        );
    } else {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _orderController!.actionError ?? 'Unable to cancel order.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.alertRed,
          ),
        );
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  Color _statusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.paymentPending:
        return AppColors.terracotta;
      case OrderStatus.paid:
      case OrderStatus.delivered:
        return AppColors.success;
      case OrderStatus.processing:
      case OrderStatus.readyForPickup:
      case OrderStatus.dispatched:
      case OrderStatus.outForDelivery:
        return AppColors.darkGrey;
      case OrderStatus.cancelled:
      case OrderStatus.refunded:
        return AppColors.alertRed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).storefrontController.settings;
    final orderController = _orderController!;
    final refundController = _refundController!;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _didMutate);
        }
      },
      child: Scaffold(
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
            onPressed: () => Navigator.pop(context, _didMutate),
          ),
          title: Text(
            'ORDER DETAILS',
            style: AppTypography.headingSmall.copyWith(
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([orderController, refundController]),
            builder: (context, _) {
              final detail = orderController.selectedOrder;
              final refund = refundController.currentRefund;

              if (orderController.isLoadingDetail && detail == null) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.black,
                    strokeWidth: 2,
                  ),
                );
              }

              if (detail == null && orderController.detailError != null) {
                return _buildErrorState(orderController.detailError!);
              }

              final now = (widget.clock ?? DateTime.now)();

              return RefreshIndicator(
                color: AppColors.black,
                onRefresh: _refreshAll,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSummaryCard(detail),
                      if (detail != null && detail.isCashDue) ...[
                        const SizedBox(height: 14),
                        CashDueSlip(
                          amount: detail.totalAmount,
                          currency: detail.currency,
                          exchangeRate: detail.exchangeRate,
                          orderNumber: detail.orderNumber,
                        ),
                      ],
                      if (refund != null) ...[
                        const SizedBox(height: 14),
                        _buildRefundBanner(detail, refund),
                      ],
                      if (detail != null) ...[
                        _buildActionsSection(detail, refund, now),
                      ],
                      if (detail?.shippingAddress != null) ...[
                        const SizedBox(height: 14),
                        _buildShippingCard(detail!.shippingAddress!),
                      ],
                      if (detail != null && detail.items.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _buildItemsSection(detail),
                      ],
                      if (detail != null) ...[
                        const SizedBox(height: 14),
                        _buildPriceBreakdownCard(detail),
                      ],
                      if (detail != null &&
                          detail.statusHistory.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _buildStatusTimelineCard(detail.statusHistory),
                      ],
                      const SizedBox(height: 14),
                      _buildRefundPolicyCard(
                        settings.refundSummaryFor(
                          isCashOnDelivery: detail?.isCashOnDelivery ?? false,
                        ),
                        detail,
                      ),
                      const SizedBox(height: 24),
                      AppButton(
                        text: 'CONTINUE SHOPPING',
                        onPressed: () => Navigator.popUntil(
                          context,
                          (route) => route.isFirst,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(OrderDetail? detail) {
    final badgeColor = detail != null
        ? _statusColor(detail.status)
        : AppColors.darkGrey;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 6,
              children: [
                Text(
                  detail != null && detail.orderNumber.isNotEmpty
                      ? 'Order ${detail.orderNumber}'
                      : 'Order ${widget.orderId}',
                  style: AppTypography.headingMedium.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (detail != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      detail.status.label.toUpperCase(),
                      style: AppTypography.badge.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 12),
            _row('Status', detail.status.label),
            if (detail.createdAt != null) ...[
              const SizedBox(height: 8),
              _row('Order Date', _formatDate(detail.createdAt)),
            ],
            const SizedBox(height: 8),
            _row('Payment Method', paymentMethodLabel(detail.paymentMethod)),
            // For cash it only repeats the order number.
            if (!detail.isCashOnDelivery &&
                detail.paymentTransactionId != null &&
                detail.paymentTransactionId!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _row('Transaction ID', detail.paymentTransactionId!),
            ],
            const SizedBox(height: 8),
            _row(
              'Total Amount',
              '${detail.totalAmount.toCurrency()} ${detail.currency}',
              bold: true,
            ),
            if (detail.hasVisibleEstimatedShipDate) ...[
              const SizedBox(height: 8),
              _row('Estimated Ship Date', detail.estimatedShipDate!),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildRefundBanner(OrderDetail? detail, RefundModel refund) {
    final color = refund.status == RefundStatus.rejected
        ? AppColors.alertRed
        : (refund.status == RefundStatus.completed
              ? AppColors.success
              : AppColors.terracotta);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'REFUND ${refund.status.label.toUpperCase()}',
                  style: AppTypography.badge.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Text(
                '${refund.amount.toCurrency()} ${refund.currency}',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          if (refund.reviewNote != null &&
              refund.reviewNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              refund.reviewNote!,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (refund.payoutReference != null &&
              refund.payoutReference!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Payout Ref: ${refund.payoutReference}',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (detail != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _openRefundScreen(detail, initialRefund: refund),
              child: Text(
                'VIEW REFUND DETAILS',
                style: AppTypography.badge.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionsSection(
    OrderDetail detail,
    RefundModel? refund,
    DateTime now,
  ) {
    final canPay = detail.canPayNow(now: now);
    final canCancel = detail.canCancel;
    final canRequestRefund =
        refund == null && detail.isRefundEligible(now: now);
    final windowExpired =
        refund == null &&
        detail.isRefundableStatus &&
        detail.isRefundWindowExpired(now: now);

    if (!canPay &&
        !canCancel &&
        refund == null &&
        !canRequestRefund &&
        !windowExpired) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canPay) ...[
            AppButton(text: 'PAY NOW', onPressed: () => _openPayNow(detail)),
            if (canCancel) const SizedBox(height: 10),
          ],
          if (canCancel)
            OutlinedButton(
              onPressed: _orderController!.isCancelling
                  ? null
                  : () => _confirmCancelOrder(detail),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                side: const BorderSide(color: AppColors.alertRed, width: 1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
              child: _orderController!.isCancelling
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.alertRed,
                      ),
                    )
                  : Text(
                      'CANCEL ORDER',
                      style: AppTypography.button.copyWith(
                        color: AppColors.alertRed,
                      ),
                    ),
            ),
          if (refund != null) ...[
            AppButton.outlined(
              text: 'VIEW REFUND STATUS',
              onPressed: () => _openRefundScreen(detail, initialRefund: refund),
            ),
          ] else if (canRequestRefund) ...[
            AppButton.outlined(
              text: 'REQUEST REFUND',
              onPressed: () => _openRefundScreen(detail),
            ),
          ] else if (windowExpired && detail.refundEligibleUntil != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                'Refund window expired on ${_formatDate(detail.refundEligibleUntil!)}',
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildShippingCard(ShippingAddressSnapshot address) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SHIPPING ADDRESS',
            style: AppTypography.badge.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            address.recipientName,
            style: AppTypography.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (address.recipientPhone.isNotEmpty)
            Text(
              address.recipientPhone,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          const SizedBox(height: 4),
          Text(address.formattedAddress, style: AppTypography.bodySmall),
        ],
      ),
    );
  }

  Widget _buildItemsSection(OrderDetail detail) {
    final items = detail.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ITEMS (${items.length})',
          style: AppTypography.badge.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        ...items.map((item) => _buildItemCard(item, detail.status)),
      ],
    );
  }

  Widget _buildItemCard(CheckoutItemSnapshot item, OrderStatus status) {
    final canOpen = item.productId > 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canOpen ? () => _openProduct(item) : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: SizedBox(
                        width: 52,
                        height: 68,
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
                            style: AppTypography.headingSmall.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.colorName.isNotEmpty ? '${item.colorName} · ' : ''}Size ${item.size} · Qty ${item.quantity}',
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.lineTotal.toCurrency(),
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (canOpen && status == OrderStatus.delivered) ...[
                  const SizedBox(height: 10),
                  AppButton.outlined(
                    text: 'WRITE A REVIEW',
                    height: 44,
                    onPressed: () => _openProduct(item, openReview: true),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPriceBreakdownCard(OrderDetail detail) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PRICE BREAKDOWN',
            style: AppTypography.badge.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          _row(
            'Subtotal',
            '${detail.subtotal.toCurrency()} ${detail.currency}',
          ),
          const SizedBox(height: 8),
          _row(
            'Shipping',
            detail.shippingFee <= 0
                ? 'FREE'
                : '${detail.shippingFee.toCurrency()} ${detail.currency}',
          ),
          if (detail.discountAmount > 0) ...[
            const SizedBox(height: 8),
            _row(
              'Discount',
              '-${detail.discountAmount.toCurrency()} ${detail.currency}',
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: AppColors.border),
          ),
          _row(
            'Total',
            '${detail.totalAmount.toCurrency()} ${detail.currency}',
            bold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusTimelineCard(List<OrderStatusHistoryEntry> history) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'STATUS TIMELINE',
            style: AppTypography.badge.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          ...history.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            final isLast = index == history.length - 1;
            // Lets the line stretch to the height of the text beside it.
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: index == 0
                              ? AppColors.black
                              : AppColors.borderDark,
                          shape: BoxShape.circle,
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(width: 1, color: AppColors.border),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(
                                  OrderStatus.fromApiValue(item.toStatus).label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                if (item.changedAt != null)
                                  Text(
                                    _formatDateTime(item.changedAt),
                                    style: AppTypography.bodySmall.copyWith(
                                      fontSize: 11,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (item.note != null &&
                              item.note!.trim().isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.note!,
                              style: AppTypography.bodySmall.copyWith(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRefundPolicyCard(String summary, OrderDetail? detail) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'REFUND POLICY',
            style: AppTypography.badge.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            summary,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (detail?.refundEligibleUntil != null &&
              detail!.isRefundableStatus) ...[
            const SizedBox(height: 6),
            Text(
              'Refund eligible until ${_formatDate(detail.refundEligibleUntil!)}',
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: AppColors.placeholder,
            ),
            const SizedBox(height: 16),
            Text(
              'UNABLE TO LOAD ORDER',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(text: 'RETRY', onPressed: _refreshAll),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Row(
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
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
