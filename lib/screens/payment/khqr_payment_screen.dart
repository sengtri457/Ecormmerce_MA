import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controllers/khqr_payment_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/checkout_models.dart';
import '../../models/payment_models.dart';
import '../../repositories/payment_repository.dart';
import '../../widgets/app_button.dart';
import 'payment_success_screen.dart';

class KhqrPaymentScreen extends StatefulWidget {
  final CheckoutOrder order;
  final Future<bool> Function(Uri uri)? onLaunchDeepLink;

  const KhqrPaymentScreen({
    super.key,
    required this.order,
    this.onLaunchDeepLink,
  });

  @override
  State<KhqrPaymentScreen> createState() => _KhqrPaymentScreenState();
}

class _KhqrPaymentScreenState extends State<KhqrPaymentScreen> {
  KhqrPaymentController? _controller;
  bool _didInit = false;
  bool _navigatedToSuccess = false;
  bool _shouldAutoInitiate = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    _controller = deps.createKhqrPaymentController();
    _shouldAutoInitiate =
        deps.paymentRepository is! RemotePaymentRepository ||
        deps.config.hasSupabaseConfig;

    if (_shouldAutoInitiate && widget.order.orderId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller?.initiate(orderId: widget.order.orderId);
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _openDeepLink(String deepLink) async {
    final uri = Uri.tryParse(deepLink);
    if (uri == null) return;
    final launcher =
        widget.onLaunchDeepLink ??
        (target) => launchUrl(target, mode: LaunchMode.externalApplication);
    final launched = await launcher(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unable to open Bakong app on this device.'),
            backgroundColor: AppColors.alertRed,
          ),
        );
    }
  }

  void _maybeNavigateToSuccess(KhqrPayment payment) {
    if (_navigatedToSuccess || !payment.isPaid) return;
    _navigatedToSuccess = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentSuccessScreen(
            order: widget.order,
            payment: payment,
          ),
        ),
      );
    });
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
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'BAKONG KHQR PAYMENT',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.6,
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final payment = controller.payment;
          if (payment != null && controller.isPaid) {
            _maybeNavigateToSuccess(payment);
          }

          if (controller.isInitiating && payment == null) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    color: AppColors.black,
                    strokeWidth: 2,
                  ),
                  SizedBox(height: 16),
                  Text('Generating Bakong KHQR...'),
                ],
              ),
            );
          }

          if (controller.errorMessage != null && payment == null) {
            return _buildErrorState(controller);
          }

          if (controller.isExpired && payment != null) {
            return _buildExpiredState(controller);
          }

          if ((controller.isCancelled || controller.isFailed) &&
              payment != null) {
            return _buildFailedOrCancelledState(controller, payment);
          }

          if (payment == null) {
            return _buildManualStartFallback(controller);
          }

          return _buildActiveQrBody(controller, payment);
        },
      ),
    );
  }

  Widget _buildActiveQrBody(
    KhqrPaymentController controller,
    KhqrPayment payment,
  ) {
    final cooldownSeconds = controller.cooldownSecondsRemaining;
    final verifyButtonLabel = controller.isInVerifyCooldown
        ? 'WAIT ${cooldownSeconds}s...'
        : 'CHECK PAYMENT STATUS';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                Text(
                  'Order ${widget.order.orderNumber}',
                  style: AppTypography.badge.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${payment.amount.toCurrency()} ${payment.currency}',
                  style: AppTypography.displayLarge.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (payment.expiresAt != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.timer_outlined,
                          size: 15,
                          color: AppColors.black,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Expires in ${controller.formattedCountdown}',
                          style: AppTypography.badge.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border, width: 1.4),
                  ),
                  child: QrImageView(
                    data: payment.qrPayload,
                    version: QrVersions.auto,
                    size: 220,
                    backgroundColor: AppColors.white,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Scan with Bakong or any supported KHQR banking app.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                if (widget.order.estimatedShipDate != null &&
                    widget.order.estimatedShipDate!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Estimated Ship Date: ${widget.order.estimatedShipDate}',
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (controller.infoMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                controller.infoMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
          if (controller.errorMessage != null) ...[
            const SizedBox(height: 12),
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
                controller.errorMessage!,
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.alertRed,
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          if (payment.hasDeepLink) ...[
            AppButton(
              text: 'OPEN IN BAKONG',
              onPressed: () => _openDeepLink(payment.deepLink!),
            ),
            const SizedBox(height: 12),
          ],
          AppButton(
            text: verifyButtonLabel,
            variant: payment.hasDeepLink
                ? AppButtonVariant.outlined
                : AppButtonVariant.primary,
            isLoading: controller.isVerifying,
            onPressed: controller.canVerifyManually
                ? () => controller.verifyNow(isManual: true)
                : null,
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'CANCEL & RETURN TO STORE',
            onPressed: () {
              controller.stopPolling();
              Navigator.popUntil(context, (route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildExpiredState(KhqrPaymentController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.timer_off_outlined,
              size: 52,
              color: AppColors.alertRed,
            ),
            const SizedBox(height: 16),
            Text(
              'PAYMENT EXPIRED',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              'This Bakong KHQR session has expired. If you already paid, check status below.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(
              text: 'CHECK STATUS',
              onPressed: controller.refreshStatus,
            ),
            const SizedBox(height: 12),
            AppButton.outlined(
              text: 'BACK TO STORE',
              onPressed: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFailedOrCancelledState(
    KhqrPaymentController controller,
    KhqrPayment payment,
  ) {
    final isCancelled = controller.isCancelled;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 52,
              color: AppColors.alertRed,
            ),
            const SizedBox(height: 16),
            Text(
              isCancelled ? 'PAYMENT CANCELLED' : 'PAYMENT FAILED',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              payment.failureReason ??
                  (isCancelled
                      ? 'This order has been cancelled.'
                      : 'Unable to verify payment. Please try again.'),
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            if (!isCancelled) ...[
              AppButton(
                text: 'RETRY PAYMENT',
                onPressed: () =>
                    controller.initiate(orderId: widget.order.orderId),
              ),
              const SizedBox(height: 12),
            ],
            AppButton.outlined(
              text: 'BACK TO STORE',
              onPressed: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(KhqrPaymentController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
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
              'UNABLE TO START PAYMENT',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              controller.errorMessage!,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(
              text: 'RETRY KHQR',
              onPressed: () =>
                  controller.initiate(orderId: widget.order.orderId),
            ),
            const SizedBox(height: 12),
            AppButton.outlined(
              text: 'BACK TO STORE',
              onPressed: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualStartFallback(KhqrPaymentController controller) {
    final order = widget.order;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order ${order.orderNumber}',
                  style: AppTypography.headingMedium.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                _infoRow(
                  'Total Due',
                  '${order.totalAmount.toCurrency()} ${order.currency}',
                ),
                if (order.estimatedShipDate != null &&
                    order.estimatedShipDate!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _infoRow('Estimated Ship Date', order.estimatedShipDate!),
                ],
                if (order.refundWindowDays != null) ...[
                  const SizedBox(height: 8),
                  _infoRow('Refund Window', '${order.refundWindowDays} days'),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          AppButton(
            text: 'GENERATE BAKONG KHQR',
            onPressed: () => controller.initiate(orderId: order.orderId),
          ),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'BACK TO STORE',
            onPressed: () =>
                Navigator.popUntil(context, (route) => route.isFirst),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
