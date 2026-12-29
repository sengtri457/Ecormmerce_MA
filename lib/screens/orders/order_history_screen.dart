import 'package:flutter/material.dart';
import '../../controllers/order_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/date_helper.dart';
import '../../models/order_models.dart';
import '../../repositories/order_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/load_more_footer.dart';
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
    if (_controller?.loadMoreError != null) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _controller?.loadMore();
    }
  }

  Future<void> _refresh(OrderController controller) async {
    await controller.loadOrders();
    // With no orders on screen, the error page already says this.
    final error = controller.errorMessage;
    if (!mounted || error == null || controller.orders.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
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
    var changed = false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(
          orderId: order.orderId,
          onChanged: () => changed = true,
        ),
      ),
    );
    if (changed && mounted) {
      await controller?.loadOrders();
    }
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
        return AppColors.textPrimary;
      case OrderStatus.cancelled:
      case OrderStatus.refunded:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final controller = _controller!;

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
                  borderRadius: BorderRadius.circular(AppRadius.control),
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
      return AppWireframe.list();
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
      onRefresh: () => _refresh(controller),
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
    final created = DateHelper.format(order.createdAt);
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      order.status.headline,
                      style: AppTypography.headingMedium.copyWith(
                        color: _statusColor(order.status),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    order.currency == 'USD'
                        ? order.totalAmount.toCurrency()
                        : '${order.totalAmount.toCurrency()} ${order.currency}',
                    style: AppTypography.price(fontSize: 15),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                created.isNotEmpty ? '$created, $itemLabel' : itemLabel,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                order.orderNumber.isNotEmpty
                    ? order.orderNumber
                    : 'Order ${order.orderId}',
                style: AppTypography.bodySmall,
              ),
              if (order.isCashDue || order.hasVisibleEstimatedShipDate)
                const SizedBox(height: 8),
              if (order.isCashDue)
                _infoLine(
                  Icons.payments_outlined,
                  'Pay ${order.totalAmount.toCurrency()} in cash on delivery',
                ),
              if (order.hasVisibleEstimatedShipDate)
                _infoLine(
                  Icons.local_shipping_outlined,
                  'Estimated ship date: ${DateHelper.formatIso(order.estimatedShipDate)}',
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoLine(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textPrimary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationFooter(OrderController controller) {
    if (controller.isLoadingMore || controller.loadMoreError != null) {
      return LoadMoreFooter(
        error: controller.loadMoreError,
        onRetry: controller.loadMore,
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
              'Sign in to view orders',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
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
              'Unable to load orders',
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
        'No orders yet',
        'Your completed and pending orders will appear here.',
      ),
      OrderFilter.receipts => (
        'No receipts yet',
        'Orders you have paid for will appear here.',
      ),
      _ => (
        'No ${filter.label.toLowerCase()} orders',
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
              style: AppTypography.displaySmall,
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
