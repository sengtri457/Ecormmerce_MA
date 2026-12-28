import 'package:flutter/material.dart';
import '../../controllers/refund_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/store_policy_copy.dart';
import '../../models/order_models.dart';
import '../../models/refund_models.dart';
import '../../repositories/refund_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

class RefundRequestScreen extends StatefulWidget {
  final OrderDetail order;
  final RefundModel? initialRefund;
  final DateTime Function()? clock;

  const RefundRequestScreen({
    super.key,
    required this.order,
    this.initialRefund,
    this.clock,
  });

  @override
  State<RefundRequestScreen> createState() => _RefundRequestScreenState();
}

class _RefundRequestScreenState extends State<RefundRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  final _accountController = TextEditingController();

  RefundController? _controller;
  bool _didInit = false;
  bool _didMutate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    _controller = deps.createRefundController()
      ..seedRefund(widget.initialRefund);

    final canAutoLoad =
        deps.refundRepository is! RemoteRefundRepository ||
        deps.config.hasSupabaseConfig;
    if (widget.initialRefund == null && canAutoLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller?.loadOrderRefund(widget.order.orderId);
      });
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _accountController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);
    final refund = await _controller!.submitRefundRequest(
      orderId: widget.order.orderId,
      reason: _reasonController.text,
      customerRefundAccount: _accountController.text,
    );
    if (!mounted) return;
    if (refund != null) {
      _didMutate = true;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Refund request submitted.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.black,
          ),
        );
    }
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

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  Color _statusColor(RefundStatus status) {
    switch (status) {
      case RefundStatus.requested:
        return AppColors.terracotta;
      case RefundStatus.approved:
      case RefundStatus.completed:
        return AppColors.success;
      case RefundStatus.rejected:
        return AppColors.alertRed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final settings = AppScope.of(context).storefrontController.settings;
    final now = (widget.clock ?? DateTime.now)();
    final isEligible = widget.order.isRefundEligible(now: now);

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
            'REFUND REQUEST',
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
            if (controller.isLoading && controller.currentRefund == null) {
              return const Center(
                child: CircularProgressIndicator(
                  color: AppColors.black,
                  strokeWidth: 2,
                ),
              );
            }

            final refund = controller.currentRefund;
            // Without an answer there may already be a request for this order.
            final loadFailed = refund == null && controller.loadError != null;
            final error = controller.submitError ?? controller.loadError;
            final showForm =
                !loadFailed &&
                (refund == null || refund.status.canResubmit) &&
                isEligible;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildOrderHeader(
                    settings.refundSummaryFor(
                      isCashOnDelivery: widget.order.isCashOnDelivery,
                    ),
                  ),
                  if (refund != null) ...[
                    const SizedBox(height: 14),
                    _buildRefundStatusCard(refund, controller),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.alertRed.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.alertRed.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        error,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.alertRed,
                        ),
                      ),
                    ),
                  ],
                  if (loadFailed) ...[
                    const SizedBox(height: 14),
                    AppButton.outlined(
                      text: 'RETRY',
                      onPressed: () =>
                          controller.loadOrderRefund(widget.order.orderId),
                    ),
                  ] else if (showForm) ...[
                    const SizedBox(height: 14),
                    _buildFormCard(controller, isResubmit: refund != null),
                  ] else if (refund == null && !isEligible) ...[
                    const SizedBox(height: 14),
                    _buildIneligibleNotice(),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildOrderHeader(String refundPolicySummary) {
    final order = widget.order;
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
            order.orderNumber.isNotEmpty
                ? 'Order ${order.orderNumber}'
                : 'Order ${order.orderId}',
            style: AppTypography.headingMedium.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _row('Order Status', order.status.label),
          const SizedBox(height: 6),
          _row(
            'Refundable Amount',
            '${order.totalAmount.toCurrency()} ${order.currency}',
            bold: true,
          ),
          if (order.refundEligibleUntil != null) ...[
            const SizedBox(height: 6),
            _row('Eligible Until', _formatDate(order.refundEligibleUntil)),
          ],
          const SizedBox(height: 10),
          Text(
            refundPolicySummary,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRefundStatusCard(
    RefundModel refund,
    RefundController controller,
  ) {
    final color = _statusColor(refund.status);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'CURRENT REFUND STATUS',
                  style: AppTypography.badge.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.micro),
                ),
                child: Text(
                  refund.status.label.toUpperCase(),
                  style: AppTypography.badge.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: color,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _row(
            'Amount',
            '${refund.amount.toCurrency()} ${refund.currency}',
            bold: true,
          ),
          const SizedBox(height: 8),
          _row('Reason', refund.reason),
          if (refund.customerRefundAccount != null &&
              refund.customerRefundAccount!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _row('Refund Account', refund.customerRefundAccount!),
          ],
          if (refund.createdAt != null) ...[
            const SizedBox(height: 8),
            _row('Submitted', _formatDateTime(refund.createdAt)),
          ],
          if (refund.reviewedAt != null) ...[
            const SizedBox(height: 8),
            _row('Reviewed', _formatDateTime(refund.reviewedAt)),
          ],
          if (refund.completedAt != null) ...[
            const SizedBox(height: 8),
            _row('Completed', _formatDateTime(refund.completedAt)),
          ],
          if (refund.payoutReference != null &&
              refund.payoutReference!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _row('Payout Reference', refund.payoutReference!),
          ],
          if (refund.reviewNote != null &&
              refund.reviewNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'REVIEW NOTE',
                    style: AppTypography.badge.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: color,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    refund.reviewNote!,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          AppButton.outlined(
            text: 'REFRESH STATUS',
            onPressed: () => controller.loadOrderRefund(widget.order.orderId),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard(
    RefundController controller, {
    required bool isResubmit,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isResubmit ? 'SUBMIT NEW REQUEST' : 'REQUEST DETAILS',
              style: AppTypography.badge.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Refund Reason *',
              hint: 'Explain the issue with your order',
              controller: _reasonController,
              maxLength: 1000,
              maxLines: 4,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please describe the reason for your refund request.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Refund Account (Optional)',
              hint: 'Bakong ID or bank account for payout',
              controller: _accountController,
              maxLength: 120,
            ),
            const SizedBox(height: 18),
            AppButton(
              text: 'SUBMIT REFUND REQUEST',
              isLoading: controller.isSubmitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIneligibleNotice() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        'This order is not currently eligible for a refund request. Refunds are available for Paid, Processing, Ready for Pickup, or Delivered orders within the allowed refund window.',
        style: AppTypography.bodySmall.copyWith(
          color: AppColors.textSecondary,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTypography.bodySmall.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
