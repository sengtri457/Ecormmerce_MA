import 'package:flutter/material.dart';
import '../../controllers/refund_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/date_helper.dart';
import '../../models/refund_models.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_wireframe.dart';
import '../orders/order_detail_screen.dart';
import 'refund_request_screen.dart';

/// Every refund the shopper asked for, newest first.
class MyRefundsScreen extends StatefulWidget {
  const MyRefundsScreen({super.key});

  @override
  State<MyRefundsScreen> createState() => _MyRefundsScreenState();
}

class _MyRefundsScreenState extends State<MyRefundsScreen> {
  RefundController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) return;
    _controller = AppScope.of(context).createRefundController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller!.loadRefunds();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _openOrder(RefundModel refund) async {
    var changed = false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(
          orderId: refund.orderId,
          onChanged: () => changed = true,
        ),
      ),
    );
    if (changed && mounted) await _controller!.loadRefunds();
  }

  @override
  Widget build(BuildContext context) {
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
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'MY REFUNDS',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final refunds = controller.refunds;
          final error = controller.loadError;
          if (refunds == null && error == null) return AppWireframe.list();
          if (error != null) {
            return _message(
              icon: Icons.cloud_off_outlined,
              title: 'Unable to load refunds',
              message: error,
              action: AppButton(
                text: 'RETRY',
                isLoading: controller.isLoading,
                onPressed: controller.loadRefunds,
              ),
            );
          }
          if (refunds!.isEmpty) {
            return _message(
              icon: Icons.assignment_return_outlined,
              title: 'No refunds yet',
              message: 'To ask for one, open the order in Order History.',
            );
          }
          return RefreshIndicator(
            color: AppColors.black,
            onRefresh: controller.loadRefunds,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: refunds.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => _card(refunds[index]),
            ),
          );
        },
      ),
    );
  }

  Widget _card(RefundModel refund) {
    final requested = DateHelper.format(refund.createdAt);
    final note = refund.reviewNote?.trim() ?? '';
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openOrder(refund),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: Text(
                      refund.status.label,
                      style: AppTypography.headingMedium.copyWith(
                        color: refundStatusColor(refund.status),
                      ),
                    ),
                  ),
                  Text(
                    refund.currency == 'USD'
                        ? refund.amount.toCurrency()
                        : '${refund.amount.toCurrency()} ${refund.currency}',
                    style: AppTypography.price(fontSize: 15),
                  ),
                ],
              ),
              Text(
                'Order ${refund.orderNumber}',
                style: AppTypography.bodySmall,
              ),
              if (requested.isNotEmpty)
                Text('Requested $requested', style: AppTypography.bodySmall),
              if (note.isNotEmpty)
                Text(
                  note,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.placeholder),
          const SizedBox(height: 16),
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
          if (action != null) ...[const SizedBox(height: 24), action],
        ],
      ),
    ),
  );
}
