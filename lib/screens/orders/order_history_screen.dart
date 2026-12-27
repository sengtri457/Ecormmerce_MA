import 'package:flutter/material.dart';
import '../../controllers/order_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/order_models.dart';
import '../../repositories/order_repository.dart';
import '../../widgets/app_button.dart';
import '../auth/sign_in_screen.dart';
import 'order_detail_screen.dart';

class OrderHistoryScreen extends StatefulWidget {
  final OrderFilter initialFilter;
  final String title;

  const OrderHistoryScreen({
    super.key,
    this.initialFilter = OrderFilter.all,
    this.title = 'ORDER HISTORY',
  });

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  final ScrollController _scrollController = ScrollController();
  OrderController? _controller;
  bool _didInit = false;

  static const _filterOptions = [
    OrderFilter.all,
    OrderFilter.pending,
    OrderFilter.active,
    OrderFilter.delivered,
    OrderFilter.closed,
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    _controller = deps.createOrderController(
      initialFilter: widget.initialFilter,
    );

    final canAutoLoad =
        deps.orderRepository is! RemoteOrderRepository ||
        deps.config.hasSupabaseConfig;
    if (deps.authController.isLoggedIn && canAutoLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller?.loadOrders();
      });
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _controller?.loadMore();
    }
  }

  Future<void> _signInToOrders() async {
    final controller = _controller;
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const SignInScreen(returnOnSuccess: true),
      ),
    );
    if (signedIn == true && mounted) {
      await controller?.loadOrders();
    }
  }

  Future<void> _openOrderDetail(OrderSummary order) async {
    final controller = _controller;
    final mutated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(orderId: order.orderId),
      ),
    );
    if (mutated == true && mounted) {
      await controller?.loadOrders();
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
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
    final deps = AppScope.of(context);
    final controller = _controller!;

    return Scaffold(
      backgroundColor: AppColors.surfaceLight,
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
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.title,
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([deps.authController, controller]),
        builder: (context, _) {
          if (!deps.authController.isLoggedIn) {
            return _buildGuestPrompt();
          }

          return Column(
            children: [
              // Receipts is its own list, with nothing to filter.
              if (widget.initialFilter != OrderFilter.receipts)
                _buildFilterBar(controller),
              Expanded(child: _buildBody(controller)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterBar(OrderController controller) {
    return Container(
      width: double.infinity,
      color: AppColors.white,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: _filterOptions.map((option) {
            final isSelected = controller.filter == option;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  option.label,
                  // A chip measures its label before the web font arrives.
                  overflow: TextOverflow.visible,
                  style: AppTypography.badge.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? AppColors.white : AppColors.textPrimary,
                  ),
                ),
                selected: isSelected,
                selectedColor: AppColors.black,
                backgroundColor: AppColors.surfaceLight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected ? AppColors.black : AppColors.border,
                  ),
                ),
                showCheckmark: false,
                onSelected: (_) => controller.setFilter(option),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildBody(OrderController controller) {
    if (controller.isLoading && controller.orders.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: AppColors.black,
          strokeWidth: 2,
        ),
      );
    }

    if (controller.errorMessage != null && controller.orders.isEmpty) {
      return _buildErrorState(
        controller.errorMessage!,
        () => controller.loadOrders(),
      );
    }

    if (controller.orders.isEmpty) {
      return _buildEmptyState(controller);
    }

    final itemCount = controller.orders.length + (controller.hasNext ? 1 : 0);

    return RefreshIndicator(
      color: AppColors.black,
      onRefresh: () => controller.loadOrders(),
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= controller.orders.length) {
            return _buildPaginationFooter(controller);
          }
          return _buildOrderCard(controller.orders[index]);
        },
      ),
    );
  }

  Widget _buildOrderCard(OrderSummary order) {
    final badgeColor = _statusColor(order.status);
    final created = _formatDate(order.createdAt);
    final itemLabel = order.itemCount == 1
        ? '1 item'
        : '${order.itemCount} items';

    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: () => _openOrderDetail(order),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The status moves below the number when both do not fit.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      order.orderNumber.isNotEmpty
                          ? order.orderNumber
                          : 'Order ${order.orderId}',
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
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
                        order.status.label.toUpperCase(),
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
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      created.isNotEmpty ? '$created · $itemLabel' : itemLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${order.totalAmount.toCurrency()} ${order.currency}',
                    style: AppTypography.headingSmall.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (order.isCashDue || order.hasVisibleEstimatedShipDate) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (order.isCashDue)
                      _infoChip(
                        Icons.payments_outlined,
                        'Pay ${order.totalAmount.toCurrency()} in cash on delivery',
                      ),
                    if (order.hasVisibleEstimatedShipDate)
                      _infoChip(
                        Icons.local_shipping_outlined,
                        'Estimated Ship Date: ${order.estimatedShipDate}',
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textPrimary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: AppTypography.badge.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationFooter(OrderController controller) {
    if (controller.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              color: AppColors.black,
              strokeWidth: 2,
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: AppButton.outlined(
        text: 'LOAD MORE',
        onPressed: controller.loadMore,
      ),
    );
  }

  Widget _buildGuestPrompt() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.receipt_long_outlined,
              size: 48,
              color: AppColors.placeholder,
            ),
            const SizedBox(height: 16),
            Text(
              'SIGN IN TO VIEW ORDERS',
              textAlign: TextAlign.center,
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              'Track order status, complete pending payments, and manage refund requests.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(text: 'SIGN IN', onPressed: _signInToOrders),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message, VoidCallback onRetry) {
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
              'UNABLE TO LOAD ORDERS',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(text: 'RETRY', onPressed: onRetry),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(OrderController controller) {
    final filter = controller.filter;
    final (title, message) = switch (filter) {
      OrderFilter.all => (
        'NO ORDERS YET',
        'Your completed and pending orders will appear here.',
      ),
      OrderFilter.receipts => (
        'NO RECEIPTS YET',
        'Orders you have paid for will appear here.',
      ),
      _ => (
        'NO ${filter.label.toUpperCase()} ORDERS',
        'Try another filter to view your other orders.',
      ),
    };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.local_shipping_outlined,
                size: 36,
                color: AppColors.placeholder,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            if (filter != OrderFilter.all &&
                filter != OrderFilter.receipts) ...[
              const SizedBox(height: 24),
              AppButton.outlined(
                text: 'SHOW ALL ORDERS',
                onPressed: () => controller.setFilter(OrderFilter.all),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
