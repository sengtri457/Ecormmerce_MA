import 'package:flutter/material.dart';
import '../../controllers/order_controller.dart';
import '../../controllers/refund_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/date_helper.dart';
import '../../helpers/store_policy_copy.dart';
import '../../models/checkout_models.dart';
import '../../models/order_models.dart';
import '../../models/refund_models.dart';
import '../../repositories/order_repository.dart';
import '../../repositories/refund_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/contact_sheet.dart';
import '../bag/shopping_bag_screen.dart';
import '../main_nav_screen.dart';
import '../payment/khqr_payment_screen.dart';
import '../product/product_detail_screen.dart';
import '../refunds/refund_request_screen.dart';
import 'receipt_screen.dart';
import 'widgets/cancel_order_dialog.dart';
import 'widgets/order_overview.dart';
import 'widgets/pay_in_cash_dialog.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  final CheckoutOrder? initialOrder;
  final DateTime Function()? clock;

  /// Called when the order was paid, cancelled or refunded here.
  final VoidCallback? onChanged;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.initialOrder,
    this.clock,
    this.onChanged,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  OrderController? _orderController;
  RefundController? _refundController;
  bool _didInit = false;
  bool _canFetchOrders = false;
  bool _canFetchRefunds = false;
  bool _isBuyingAgain = false;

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
    widget.onChanged?.call();
    await _refreshAll();
  }

  Future<void> _payInCash(OrderDetail detail) async {
    final confirmed = await confirmPayInCash(
      context,
      orderNumber: detail.orderNumber,
      amount: detail.totalAmount,
      currency: detail.currency,
    );
    if (!confirmed || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final updated = await _orderController!.switchToCash(detail.orderId);
    if (!mounted) return;

    final String message;
    if (updated == null) {
      message =
          _orderController!.actionError ?? 'Unable to change the payment.';
    } else if (OrderDetail.fromCheckoutOrder(updated).isCashOnDelivery) {
      message = 'You will pay in cash when the order arrives.';
    } else {
      message = 'Your QR payment arrived, so this order is already paid.';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: updated != null
              ? AppColors.black
              : AppColors.alertRed,
        ),
      );
    if (updated != null) widget.onChanged?.call();
    await _refreshAll();
  }

  Future<void> _buyAgain(OrderDetail detail) async {
    setState(() => _isBuyingAgain = true);
    final cart = AppScope.of(context).cartController;
    final messenger = ScaffoldMessenger.of(context);
    final missing = <String>[];
    final reasons = <String>{};
    for (final item in detail.items) {
      final added = await cart.addItem(
        variantId: item.variantId,
        quantity: item.quantity,
      );
      if (added) continue;
      missing.add(item.title);
      reasons.add(cart.errorMessage ?? 'Please try again.');
    }
    if (!mounted) return;
    setState(() => _isBuyingAgain = false);

    if (missing.length < detail.items.length) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ShoppingBagScreen()),
      );
    }
    if (missing.isEmpty) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            [
              'Not added to your bag: ${missing.join(', ')}.',
              if (reasons.length == 1) reasons.single,
            ].join(' '),
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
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
    var changed = false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RefundRequestScreen(
          order: detail,
          initialRefund: initialRefund,
          clock: widget.clock,
          onChanged: () => changed = true,
        ),
      ),
    );
    if (changed && mounted) {
      widget.onChanged?.call();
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
      widget.onChanged?.call();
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

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).storefrontController.settings;
    final orderController = _orderController!;
    final refundController = _refundController!;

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
          'ORDER DETAILS',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([orderController, refundController]),
        builder: (context, _) {
          final detail = orderController.selectedOrder;
          final refund = refundController.currentRefund;

          if (orderController.isLoadingDetail && detail == null) {
            return AppWireframe.list();
          }

          if (detail == null && orderController.detailError != null) {
            return _buildErrorState(orderController.detailError!);
          }

          final now =
              (widget.clock ?? AppScope.of(context).apiClient.serverNow)();

          return RefreshIndicator(
            color: AppColors.black,
            onRefresh: _refreshAll,
            child: OrderPageBody(
              children: [
                if (detail == null)
                  Text(
                    'Order ${widget.orderId}',
                    style: AppTypography.titleLarge,
                  )
                else ...[
                  if (orderController.detailError case final error?)
                    _buildStaleNotice(error),
                  ..._buildHeader(detail, now),
                  if (detail.canPayNow(now: now)) ...[
                    const SizedBox(height: 20),
                    AppButton(
                      text: 'PAY NOW',
                      onPressed: () => _openPayNow(detail),
                    ),
                    if (settings.offersCash && !detail.isCashOnDelivery) ...[
                      const SizedBox(height: 10),
                      AppButton.outlined(
                        text: 'PAY IN CASH INSTEAD',
                        isLoading: orderController.isSwitchingToCash,
                        onPressed: orderController.isCancelling
                            ? null
                            : () => _payInCash(detail),
                      ),
                    ],
                  ],
                  if (detail.status.isFinished && detail.items.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    AppButton(
                      text: 'BUY AGAIN',
                      isLoading: _isBuyingAgain,
                      onPressed: () => _buyAgain(detail),
                    ),
                  ],
                  if (refund != null) ...[
                    const SizedBox(height: 20),
                    _buildRefundBanner(refund),
                    const SizedBox(height: 10),
                    AppButton.outlined(
                      text: 'VIEW REFUND STATUS',
                      onPressed: () =>
                          _openRefundScreen(detail, initialRefund: refund),
                    ),
                  ],
                  if (detail.items.isNotEmpty)
                    OrderItemsSection(
                      order: detail,
                      onOpenItem: _openProduct,
                      onReviewItem: (item) =>
                          _openProduct(item, openReview: true),
                    ),
                  OrderPaymentSection(order: detail),
                  if (detail.hasReceipt) ...[
                    const SizedBox(height: 16),
                    AppButton.outlined(
                      text: 'VIEW RECEIPT',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReceiptScreen(order: detail),
                        ),
                      ),
                    ),
                  ],
                  if (detail.shippingAddress != null)
                    OrderAddressSection(address: detail.shippingAddress!),
                  _buildInfoSection(detail),
                  const SizedBox(height: 16),
                  if (detail.statusHistory.isNotEmpty)
                    _buildUpdatesSection(detail.statusHistory),
                ],
                _buildRefundSection(
                  settings.refundSummaryFor(
                    isCashOnDelivery: detail?.isCashOnDelivery ?? false,
                  ),
                  detail,
                  refund,
                  now,
                ),
                const SizedBox(height: 16),
                AppButton.outlined(
                  text: 'GET HELP WITH THIS ORDER',
                  onPressed: () => showContactSheet(
                    context,
                    settings,
                    orderNumber: detail?.orderNumber,
                  ),
                ),
                const SizedBox(height: 12),
                AppButton.outlined(
                  text: 'CONTINUE SHOPPING',
                  onPressed: () => MainNavScreen.goHome(context),
                ),
                if (detail != null && detail.canCancel) ...[
                  const SizedBox(height: 8),
                  _buildCancelButton(detail),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStaleNotice(String error) => Semantics(
    liveRegion: true,
    child: Row(
      children: [
        Expanded(
          child: Text(
            'This may be out of date. $error',
            style: AppTypography.bodySmall.copyWith(color: AppColors.alertRed),
          ),
        ),
        TextButton(
          onPressed: _refreshAll,
          child: Text(
            'RETRY',
            style: AppTypography.badge.copyWith(color: AppColors.black),
          ),
        ),
      ],
    ),
  );

  List<Widget> _buildHeader(OrderDetail detail, DateTime now) {
    // The one thing to know at this point; the rest is under Order info.
    final String? next = switch (detail) {
      OrderDetail(
        status: OrderStatus.paymentPending,
        :final paymentExpiresAt?,
      ) =>
        detail.canPayNow(now: now)
            ? 'Pay before ${TimeOfDay.fromDateTime(paymentExpiresAt.toLocal()).format(context)}, or it will be cancelled.'
            : 'The time to pay has passed. This order will be cancelled.',
      _ when detail.hasVisibleEstimatedShipDate =>
        'Estimated ship date: ${DateHelper.formatIso(detail.estimatedShipDate)}',
      _ when detail.isCashDue => 'Pay the courier in cash when it arrives.',
      OrderDetail(status: OrderStatus.delivered, :final deliveredAt?) =>
        'Arrived on ${DateHelper.format(deliveredAt)}',
      _ => null,
    };
    return [
      const SizedBox(height: 8),
      Text(detail.status.headline, style: AppTypography.titleLarge),
      if (next != null) ...[
        const SizedBox(height: 4),
        Text(next, style: AppTypography.bodyMedium),
      ],
      if (OrderProgressBar.stepsDone(detail.status) > 0) ...[
        const SizedBox(height: 24),
        OrderProgressBar(status: detail.status),
      ],
    ];
  }

  Widget _buildInfoSection(OrderDetail detail) {
    final placedOn = DateHelper.format(detail.createdAt);
    final transactionId = detail.paymentTransactionId ?? '';
    return OrderSection(
      title: 'Order info',
      children: [
        OrderInfoRow(
          'Order number',
          detail.orderNumber.isNotEmpty ? detail.orderNumber : widget.orderId,
        ),
        if (placedOn.isNotEmpty) OrderInfoRow('Placed on', placedOn),
        // For cash it only repeats the order number.
        if (!detail.isCashOnDelivery && transactionId.isNotEmpty)
          OrderInfoRow('Transaction ID', transactionId),
      ],
    );
  }

  Widget _buildRefundBanner(RefundModel refund) {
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
        ],
      ),
    );
  }

  Widget _buildCancelButton(OrderDetail detail) {
    final isCancelling = _orderController!.isCancelling;
    return TextButton(
      onPressed: isCancelling ? null : () => _confirmCancelOrder(detail),
      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: isCancelling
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
              style: AppTypography.button.copyWith(color: AppColors.alertRed),
            ),
    );
  }

  Widget _buildUpdatesSection(List<OrderStatusHistoryEntry> history) {
    return OrderExpandableSection(
      title: 'Order updates',
      children: [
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
                                  DateHelper.formatWithTime(item.changedAt),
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
    );
  }

  Widget _buildRefundSection(
    String summary,
    OrderDetail? detail,
    RefundModel? refund,
    DateTime now,
  ) {
    final until = detail?.refundEligibleUntil;
    final expired = detail?.isRefundWindowExpired(now: now) ?? false;

    return OrderExpandableSection(
      title: 'Refunds',
      // Open once a refund can be asked for.
      initiallyExpanded: detail?.isRefundableStatus ?? false,
      children: [
        Text(summary, style: AppTypography.bodyMedium),
        if (detail != null && detail.isRefundableStatus && until != null)
          Text(
            expired
                ? 'Refund window expired on ${DateHelper.format(until)}'
                : 'Refund eligible until ${DateHelper.format(until)}',
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
        if (detail != null &&
            refund == null &&
            detail.isRefundEligible(now: now)) ...[
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'REQUEST REFUND',
            onPressed: () => _openRefundScreen(detail),
          ),
        ],
      ],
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
              'Unable to load order',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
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
}
