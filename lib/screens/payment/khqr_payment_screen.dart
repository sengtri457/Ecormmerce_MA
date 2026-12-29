import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:khqr_sdk/khqr_sdk.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../controllers/khqr_payment_controller.dart';
import '../../controllers/order_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/date_helper.dart';
import '../../models/checkout_models.dart';
import '../../models/payment_method.dart';
import '../../models/payment_models.dart';
import '../../repositories/payment_repository.dart';
import '../../services/image_saver.dart';
import '../../services/khqr_payload_service.dart';
import '../../widgets/app_button.dart';
import '../main_nav_screen.dart';
import '../orders/widgets/cancel_order_dialog.dart';
import '../orders/widgets/pay_in_cash_dialog.dart';
import 'cash_order_placed_screen.dart';
import 'payment_success_screen.dart';

class KhqrPaymentScreen extends StatefulWidget {
  final CheckoutOrder order;
  final Future<bool> Function(Uri uri)? onLaunchDeepLink;
  final Future<bool> Function(Uint8List bytes, {required String name})
  onSaveImage;

  const KhqrPaymentScreen({
    super.key,
    required this.order,
    this.onLaunchDeepLink,
    this.onSaveImage = savePng,
  });

  @override
  State<KhqrPaymentScreen> createState() => _KhqrPaymentScreenState();
}

class _KhqrPaymentScreenState extends State<KhqrPaymentScreen> {
  KhqrPaymentController? _controller;
  OrderController? _orderController;
  bool _didInit = false;
  bool _navigatedToSuccess = false;
  bool _shouldAutoInitiate = false;
  bool _isSavingQr = false;
  final _qrCardKey = GlobalKey();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The shopper may be coming back from paying in their bank app.
    _lifecycle = AppLifecycleListener(
      onResume: () => _controller?.verifyNow(isManual: false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    _controller = deps.createKhqrPaymentController();
    _orderController = deps.createOrderController();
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
    _lifecycle.dispose();
    _controller?.dispose();
    _orderController?.dispose();
    super.dispose();
  }

  Future<void> _openDeepLink(String deepLink) async {
    final uri = Uri.tryParse(deepLink);
    if (uri == null) return;
    final launcher =
        widget.onLaunchDeepLink ??
        (target) => launchUrl(target, mode: LaunchMode.externalApplication);
    bool launched;
    try {
      launched = await launcher(uri);
    } on PlatformException {
      // Android throws when no app can open the link.
      launched = false;
    }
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

  Future<void> _saveQr(KhqrPayment payment) async {
    if (_isSavingQr) return;
    setState(() => _isSavingQr = true);
    var saved = false;
    try {
      saved = await widget.onSaveImage(
        await capturePng(_qrCardKey),
        name: 'khqr-${widget.order.orderNumber}',
      );
    } catch (e) {
      debugPrint('Saving the QR image failed: $e');
    }
    if (!mounted) return;
    setState(() => _isSavingQr = false);
    final expiresAt = payment.expiresAt;
    final before = expiresAt == null ? '' : ' before ${_timeOf(expiresAt)}';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? 'QR image saved. Open it in your bank app and pay$before.'
                : 'Unable to save the image. Allow access to your photos, or take a screenshot.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: saved ? AppColors.black : AppColors.alertRed,
        ),
      );
  }

  /// False once this route is popped or replaced, even while it is still
  /// mounted for its exit animation. Navigating then would pop other screens.
  bool get _isRouteActive => ModalRoute.of(context)?.isActive ?? false;

  String _timeOf(DateTime date) =>
      TimeOfDay.fromDateTime(date.toLocal()).format(context);

  Future<void> _confirmLeave(KhqrPayment payment) async {
    final expiresAt = payment.expiresAt;
    final reserved = expiresAt == null
        ? 'is reserved for a limited time'
        : 'is reserved until ${_timeOf(expiresAt)}';
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Leave payment?', style: AppTypography.headingMedium),
        content: SingleChildScrollView(
          child: Text(
            'Order ${widget.order.orderNumber} $reserved. Pay before then from Profile > Order History, or it will be cancelled automatically.',
            style: AppTypography.bodySmall,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'STAY',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.black,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              'LEAVE',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
    if (leave == true && mounted && _isRouteActive) Navigator.pop(context);
  }

  Future<void> _confirmCancelOrder() async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => CancelOrderDialog(orderNumber: widget.order.orderNumber),
    );
    if (note == null || !mounted || !_isRouteActive) return;

    final controller = _controller!;
    final messenger = ScaffoldMessenger.of(context);
    final cancelled = await _orderController!.cancelOrder(
      widget.order.orderId,
      note: note.isEmpty ? null : note,
    );
    if (!mounted || !_isRouteActive) return;

    if (cancelled != null) {
      controller.stopPolling();
      Navigator.popUntil(context, (route) => route.isFirst);
    } else if (controller.isPaid || controller.isCancelled) {
      // A poll already settled the order; the screen shows the real outcome.
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            cancelled != null
                ? 'Order cancelled.'
                : _orderController!.actionError ?? 'Unable to cancel order.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: cancelled != null
              ? AppColors.black
              : AppColors.alertRed,
        ),
      );
  }

  Future<void> _payInCash() async {
    final order = widget.order;
    final confirmed = await confirmPayInCash(
      context,
      orderNumber: order.orderNumber,
      amount: order.totalAmount,
      currency: order.currency,
    );
    if (!confirmed || !mounted || !_isRouteActive) return;

    final controller = _controller!;
    final messenger = ScaffoldMessenger.of(context);
    // A check that lands after the switch would report an error.
    controller.stopPolling();
    final updated = await _orderController!.switchToCash(order.orderId);
    if (!mounted || !_isRouteActive || controller.isPaid) return;

    if (updated != null &&
        updated.paymentMethod == PaymentMethod.cashOnDelivery.apiValue) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => CashOrderPlacedScreen(order: updated)),
      );
      return;
    }
    // Still a QR order: the next check shows that it is paid, or goes on waiting.
    controller.verifyNow(isManual: false);
    if (updated != null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            _orderController!.actionError ?? 'Unable to change the payment.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
  }

  /// Empty when the shop does not take cash.
  List<Widget> _payInCashButton() =>
      AppScope.of(context).storefrontController.settings.offersCash
      ? [
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'PAY IN CASH INSTEAD',
            isLoading: _orderController!.isSwitchingToCash,
            onPressed: _orderController!.isCancelling ? null : _payInCash,
          ),
        ]
      : const [];

  void _maybeNavigateToSuccess(KhqrPayment payment) {
    if (_navigatedToSuccess || !payment.isPaid) return;
    _navigatedToSuccess = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isRouteActive) return;
      // pushReplacement replaces the topmost route, so close any dialog first.
      final route = ModalRoute.of(context);
      Navigator.popUntil(context, (r) => r == route);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              PaymentSuccessScreen(order: widget.order, payment: payment),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller!;
    final orderController = _orderController!;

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
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'BAKONG KHQR PAYMENT',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.6,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([controller, orderController]),
          builder: (context, _) {
            final payment = controller.payment;
            if (payment != null && controller.isPaid) {
              _maybeNavigateToSuccess(payment);
            }

            return PopScope(
              // No dialog during a cancel or a switch to cash: it would say the
              // order is reserved.
              canPop:
                  payment == null ||
                  controller.isTerminal ||
                  orderController.isCancelling ||
                  orderController.isSwitchingToCash,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) _confirmLeave(payment!);
              },
              child: _buildBody(controller, payment),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(KhqrPaymentController controller, KhqrPayment? payment) {
    if (controller.isInitiating && payment == null) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: AppColors.black, strokeWidth: 2),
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

    if ((controller.isCancelled || controller.isFailed) && payment != null) {
      return _buildFailedOrCancelledState(controller, payment);
    }

    if (payment == null) {
      return _buildManualStartFallback(controller);
    }

    return _buildActiveQrBody(controller, payment);
  }

  Widget _buildActiveQrBody(
    KhqrPaymentController controller,
    KhqrPayment payment,
  ) {
    final settings = AppScope.of(context).storefrontController.settings;
    final parsed = controller.parsedQr;
    final hasValidQr = controller.hasValidQr;
    final khqrCurrency =
        parsed?.currency ?? KhqrPayloadService.parseCurrency(payment.currency);
    final receiverName = parsed?.merchantName ?? settings.storeName;
    final qrTypeNumber = hasValidQr
        ? KhqrPayloadService.resolveQrTypeNumber(payment.qrPayload)
        : 10;
    final khrEquivalent = _formatKhrEquivalent(payment);
    final metadataCaption = _formatDecodedCaption(parsed);
    final showDeepLink = payment.hasDeepLink && hasValidQr;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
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
              if (payment.expiresAt != null) ...[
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
                        controller.isTimeUp
                            ? 'Checking payment'
                            : 'Expires in ${controller.formattedCountdown}',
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
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth.isFinite
                  ? constraints.maxWidth
                  : 310.0;
              final cardWidth = maxWidth > 310.0 ? 310.0 : maxWidth;
              final card = KhqrCardWidget(
                width: cardWidth,
                qr: hasValidQr ? payment.qrPayload : 'No Content',
                qrTypeNumber: qrTypeNumber,
                qrErrorCorrectLevel: QrErrorCorrectLevel.M,
                receiverName: receiverName,
                amount: payment.amount,
                currency: khqrCurrency,
                keepIntegerDecimal:
                    payment.currency.toUpperCase() == 'USD' &&
                    payment.amount != payment.amount.toInt(),
                showEmptyAmount: false,
                showCurrencySymbol: true,
                showCurrencyLabel: true,
                alwaysShowBakongIcon: false,
                isDark: false,
                showShadow: true,
                isLoading: controller.isInitiating,
                isError: !hasValidQr,
                errorOverlay: !hasValidQr
                    ? _buildQrCardErrorOverlay(controller)
                    : null,
              );
              return RepaintBoundary(key: _qrCardKey, child: card);
            },
          ),
          const SizedBox(height: 16),
          if (khrEquivalent != null) ...[
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  khrEquivalent,
                  style: AppTypography.badge.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (metadataCaption != null) ...[
            Text(
              metadataCaption,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            'Scan with Bakong or any supported KHQR banking app. Paying on this phone? Save the image and open it in your bank app.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (hasValidQr)
            Center(
              child: TextButton.icon(
                onPressed: _isSavingQr ? null : () => _saveQr(payment),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.black,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(
                  'SAVE QR IMAGE',
                  style: AppTypography.button.copyWith(color: AppColors.black),
                ),
              ),
            ),
          if (widget.order.estimatedShipDate != null &&
              widget.order.estimatedShipDate!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Estimated Ship Date: ${DateHelper.formatIso(widget.order.estimatedShipDate)}',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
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
          if (showDeepLink) ...[
            AppButton(
              text: 'OPEN IN BAKONG',
              onPressed: () => _openDeepLink(payment.deepLink!),
            ),
            const SizedBox(height: 12),
          ],
          AppButton(
            text: 'CHECK PAYMENT STATUS',
            variant: showDeepLink
                ? AppButtonVariant.outlined
                : AppButtonVariant.primary,
            borderRadius: showDeepLink ? AppRadius.control : AppRadius.capsule,
            isLoading: controller.isCheckingManually,
            onPressed: controller.canVerifyManually
                ? controller.verifyNow
                : null,
          ),
          ..._payInCashButton(),
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'PAY LATER & RETURN TO STORE',
            onPressed: () {
              controller.stopPolling();
              MainNavScreen.goHome(context);
            },
          ),
          if (payment.expiresAt case final expiresAt?) ...[
            const SizedBox(height: 6),
            Text(
              'Your order is held until ${_timeOf(expiresAt)}. Pay from Profile > Order History.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          AppButton.outlined(
            text: 'CANCEL ORDER',
            isLoading: _orderController!.isCancelling,
            onPressed: _confirmCancelOrder,
          ),
        ],
      ),
    );
  }

  Widget _buildQrCardErrorOverlay(KhqrPaymentController controller) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.qr_code_2_outlined,
              size: 36,
              color: AppColors.alertRed,
            ),
            const SizedBox(height: 8),
            Text(
              controller.qrValidationError ?? 'Invalid KHQR payload.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.black,
                foregroundColor: AppColors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
              onPressed: () =>
                  controller.initiate(orderId: widget.order.orderId),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(
                'REGENERATE QR',
                style: AppTypography.badge.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _formatKhrEquivalent(KhqrPayment payment) {
    final rate = payment.exchangeRate;
    if (payment.currency.toUpperCase() != 'USD' ||
        rate == null ||
        rate <= 0 ||
        payment.amount <= 0) {
      return null;
    }
    final khrAmount = (payment.amount * rate).round();
    return '≈ ${_formatIntegerWithCommas(khrAmount)} KHR';
  }

  String _formatIntegerWithCommas(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  String? _formatDecodedCaption(ParsedKhqrPayload? parsed) {
    if (parsed == null || !parsed.isValid) return null;
    final parts = <String>[
      if (parsed.merchantCity != null && parsed.merchantCity!.isNotEmpty)
        parsed.merchantCity!,
      if (parsed.billNumber != null && parsed.billNumber!.isNotEmpty)
        'Bill #${parsed.billNumber!}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Widget _buildExpiredState(KhqrPaymentController controller) {
    final checkError = controller.errorMessage;
    final checkResult = checkError ?? controller.infoMessage;
    final supportEmail = AppScope.of(
      context,
    ).storefrontController.settings.supportEmail;
    return Center(
      child: SingleChildScrollView(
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
              'Payment expired',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'The payment window for order ${widget.order.orderNumber} has closed and your items are no longer reserved. If you just paid, check the status again in two minutes. If it still shows expired, contact $supportEmail with this order number.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            if (checkResult != null) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  checkResult,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: checkError != null
                        ? AppColors.alertRed
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            AppButton(
              text: 'BACK TO STORE',
              onPressed: () =>
                  Navigator.popUntil(context, (route) => route.isFirst),
            ),
            const SizedBox(height: 12),
            AppButton.outlined(
              text: 'CHECK STATUS',
              isLoading: controller.isCheckingManually,
              onPressed: controller.canVerifyManually
                  ? controller.verifyNow
                  : null,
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
      child: SingleChildScrollView(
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
              isCancelled ? 'Payment cancelled' : 'Payment failed',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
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
      child: SingleChildScrollView(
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
              'Unable to start payment',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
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
            ..._payInCashButton(),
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
                    fontWeight: FontWeight.w700,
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
                  _infoRow(
                    'Estimated Ship Date',
                    DateHelper.formatIso(order.estimatedShipDate),
                  ),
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
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
