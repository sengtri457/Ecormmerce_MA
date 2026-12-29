import 'package:flutter/material.dart';
import '../../controllers/checkout_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../helpers/date_helper.dart';
import '../../models/payment_method.dart';
import '../../models/user_profile.dart';
import '../../repositories/address_repository.dart';
import '../../repositories/checkout_repository.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_image.dart';
import '../../widgets/sticky_bottom_bar.dart';
import '../payment/cash_order_placed_screen.dart';
import '../payment/khqr_payment_screen.dart';
import '../profile/saved_addresses_screen.dart';
import 'widgets/checkout_step_header.dart';
import 'widgets/payment_method_selector.dart';

class CheckoutScreen extends StatefulWidget {
  final String? initialPromoCode;

  const CheckoutScreen({super.key, this.initialPromoCode});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  CheckoutController? _checkoutController;
  late final TextEditingController _promoController;
  final TextEditingController _notesController = TextEditingController();

  UserAddress? _selectedAddress;
  String? _appliedPromoCode;
  String? _lastPreviewRequestKey;
  bool _didInit = false;
  bool _itemsExpanded = false;
  bool _notesExpanded = false;
  late bool _promoExpanded = _appliedPromoCode != null;

  @override
  void initState() {
    super.initState();
    final initialPromo = widget.initialPromoCode?.trim();
    _appliedPromoCode = (initialPromo != null && initialPromo.isNotEmpty)
        ? initialPromo.toUpperCase()
        : null;
    _promoController = TextEditingController(text: _appliedPromoCode ?? '');
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    _checkoutController = deps.createCheckoutController();

    final shouldEnsureAddresses =
        deps.authController.isLoggedIn &&
        !deps.addressController.hasLoaded &&
        !deps.addressController.isLoading &&
        (deps.addressRepository is! RemoteAddressRepository ||
            deps.config.hasSupabaseConfig);
    final initialAddress = _resolveActiveAddress(deps);
    if (shouldEnsureAddresses || initialAddress != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (shouldEnsureAddresses &&
            deps.authController.isLoggedIn &&
            !deps.addressController.hasLoaded &&
            !deps.addressController.isLoading) {
          deps.addressController.ensureLoaded();
        }
        if (initialAddress != null) {
          _maybeRequestPreview(deps, initialAddress);
        }
      });
    }
  }

  @override
  void dispose() {
    _promoController.dispose();
    _notesController.dispose();
    _checkoutController?.dispose();
    super.dispose();
  }

  bool _useBackendCheckout(AppDependencies deps) {
    return deps.authController.isLoggedIn &&
        (deps.checkoutRepository is! RemoteCheckoutRepository ||
            deps.config.hasSupabaseConfig);
  }

  UserAddress? _resolveActiveAddress(AppDependencies deps) {
    final selected = _selectedAddress;
    if (selected != null) {
      final matched = deps.addressController.findById(selected.id);
      if (matched != null) return matched;
      if (!deps.addressController.hasLoaded) return selected;
    }
    return deps.addressController.defaultAddress;
  }

  void _maybeRequestPreview(
    AppDependencies deps,
    UserAddress? activeAddress, {
    bool force = false,
  }) {
    final controller = _checkoutController;
    if (controller == null ||
        !_useBackendCheckout(deps) ||
        activeAddress == null ||
        activeAddress.id.isEmpty) {
      return;
    }
    final promo = _appliedPromoCode ?? '';
    final requestKey = '${activeAddress.id}|$promo';
    if (!force && _lastPreviewRequestKey == requestKey) return;
    _lastPreviewRequestKey = requestKey;
    controller.loadPreview(
      shippingAddressId: activeAddress.id,
      promoCode: _appliedPromoCode,
      notes: _notesController.text,
    );
  }

  Future<void> _pickAddress(UserAddress? activeAddress) async {
    final deps = AppScope.of(context);
    final chosen = await Navigator.push<UserAddress>(
      context,
      MaterialPageRoute(
        builder: (_) => SavedAddressesScreen(
          selectionMode: true,
          selectedAddressId: activeAddress?.id,
        ),
      ),
    );
    if (chosen != null && mounted) {
      setState(() => _selectedAddress = chosen);
      _maybeRequestPreview(deps, chosen, force: true);
    }
  }

  void _applyPromo(AppDependencies deps, UserAddress? activeAddress) {
    final cleaned = _promoController.text.trim().toUpperCase();
    setState(() {
      _appliedPromoCode = cleaned.isNotEmpty ? cleaned : null;
      _promoController.text = _appliedPromoCode ?? '';
    });
    _checkoutController?.resetIdempotencyKey();
    _maybeRequestPreview(deps, activeAddress, force: true);
  }

  void _clearPromo(AppDependencies deps, UserAddress? activeAddress) {
    setState(() {
      _appliedPromoCode = null;
      _promoController.clear();
    });
    _checkoutController?.resetIdempotencyKey();
    _maybeRequestPreview(deps, activeAddress, force: true);
  }

  Future<void> _handlePlaceOrder(
    AppDependencies deps,
    UserAddress? activeAddress,
  ) async {
    if (activeAddress == null) {
      await _pickAddress(null);
      return;
    }

    final controller = _checkoutController!;
    final order = await controller.placeOrder(
      shippingAddressId: activeAddress.id,
      promoCode: _appliedPromoCode,
      notes: _notesController.text,
    );
    if (!mounted) return;

    // The bar above the button shows placeOrderError.
    if (order == null) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => order.isCashOnDelivery
            ? CashOrderPlacedScreen(order: order)
            : KhqrPaymentScreen(order: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final cartController = deps.cartController;
    final checkoutController = _checkoutController!;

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
          'CHECKOUT',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 2.0,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        // The bottom bar covers this inset itself.
        bottom: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            deps.authController,
            cartController,
            deps.addressController,
            deps.storefrontController,
            checkoutController,
          ]),
          builder: (context, _) {
            final activeAddress = _resolveActiveAddress(deps);
            final useBackend = _useBackendCheckout(deps);
            if (useBackend &&
                activeAddress != null &&
                _lastPreviewRequestKey !=
                    '${activeAddress.id}|${_appliedPromoCode ?? ''}' &&
                !checkoutController.isLoadingPreview) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _maybeRequestPreview(deps, activeAddress);
                }
              });
            }

            final preview = checkoutController.preview;

            final itemTiles = preview != null
                ? preview.items
                      .map(
                        (i) => _CheckoutItemTileData(
                          title: i.title,
                          subtitle:
                              '${i.colorName.isNotEmpty ? '${i.colorName} · ' : ''}Size ${i.size} · Qty ${i.quantity}',
                          lineTotal: i.lineTotal,
                          imageUrl: i.imageUrl ?? '',
                        ),
                      )
                      .toList()
                : cartController.cart.selectedItems
                      .map(
                        (i) => _CheckoutItemTileData(
                          title: i.title,
                          subtitle:
                              '${i.colorName.isNotEmpty ? '${i.colorName} · ' : ''}Size ${i.size} · Qty ${i.quantity}',
                          lineTotal: i.lineTotal,
                          imageUrl: i.imageUrl,
                        ),
                      )
                      .toList();

            final double subtotal = preview != null
                ? preview.subtotal
                : cartController.estimatedSubtotal;
            final double shipping = preview != null
                ? preview.shippingFee
                : cartController.estimatedShippingFee;
            final double discount = preview != null
                ? preview.discountAmount
                : cartController.discountAmount;
            final double total = preview != null
                ? preview.totalAmount
                : cartController.estimatedTotal;
            final promoCode = preview != null
                ? (preview.appliedPromoCode ?? _appliedPromoCode)
                : (cartController.appliedPromo?.code ?? _appliedPromoCode);
            final pricingNote = cartController.cart.pricingNote;
            final refundSummary =
                deps.storefrontController.settings.refundPolicySummary;

            final paymentMethod = checkoutController.selectedPaymentMethod;
            final canPlaceOrder =
                activeAddress != null &&
                paymentMethod != null &&
                !checkoutController.isPlacingOrder &&
                !checkoutController.isLoadingPreview &&
                (!useBackend ||
                    (preview != null &&
                        checkoutController.previewError == null));

            final previewError = checkoutController.previewError;
            // Stock and address errors share these status codes. Only the
            // backend's wording tells a promo error apart.
            final isPromoError =
                _appliedPromoCode != null &&
                (previewError?.toLowerCase().contains('promotion') ?? false);
            Widget previewErrorBanner() => _errorBanner(
              previewError!,
              actionLabel: 'RETRY PREVIEW',
              onAction: () =>
                  _maybeRequestPreview(deps, activeAddress, force: true),
            );

            return PopScope(
              // The order may already exist, so wait to show its outcome.
              canPop: !checkoutController.isPlacingOrder,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CheckoutStepHeader(),
                          const SizedBox(height: 20),
                          _sectionTitle('SHIPPING ADDRESS'),
                          const SizedBox(height: 10),
                          _buildShippingAddressCard(activeAddress),
                          const SizedBox(height: 20),
                          _sectionTitle('PAYMENT METHOD'),
                          const SizedBox(height: 10),
                          PaymentMethodSelector(
                            options: checkoutController.paymentMethods,
                            selected: paymentMethod,
                            total: total,
                            onChanged: checkoutController.isPlacingOrder
                                ? null
                                : checkoutController.selectPaymentMethod,
                          ),
                          const SizedBox(height: 20),
                          _disclosure(
                            title: 'PROMO CODE',
                            summary: _appliedPromoCode,
                            isExpanded: _promoExpanded,
                            onTap: () => setState(
                              () => _promoExpanded = !_promoExpanded,
                            ),
                            children: [_buildPromoRow(deps, activeAddress)],
                          ),
                          // Never hidden, because it blocks the order.
                          if (isPromoError) ...[
                            previewErrorBanner(),
                            const SizedBox(height: 10),
                          ],
                          _disclosure(
                            title: 'ORDER NOTES (OPTIONAL)',
                            summary: _notesController.text.trim().isEmpty
                                ? null
                                : 'Added',
                            isExpanded: _notesExpanded,
                            onTap: () => setState(
                              () => _notesExpanded = !_notesExpanded,
                            ),
                            children: [
                              TextField(
                                controller: _notesController,
                                maxLines: 2,
                                maxLength: 500,
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'Delivery instructions or gift note...',
                                  hintStyle: AppTypography.bodySmall.copyWith(
                                    color: AppColors.placeholder,
                                  ),
                                  filled: true,
                                  fillColor: AppColors.white,
                                  contentPadding: const EdgeInsets.all(12),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.sm,
                                    ),
                                    borderSide: const BorderSide(
                                      color: AppColors.black,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (itemTiles.isEmpty)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLight,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.card,
                                ),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                'No selected items in your shopping bag.',
                                style: AppTypography.bodySmall,
                              ),
                            )
                          else
                            _disclosure(
                              title: 'ORDER ITEMS (${itemTiles.length})',
                              isExpanded: _itemsExpanded,
                              onTap: () => setState(
                                () => _itemsExpanded = !_itemsExpanded,
                              ),
                              collapsed: _buildItemStrip(itemTiles),
                              children: [
                                for (final item in itemTiles)
                                  _buildOrderItemCard(item),
                              ],
                            ),
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(
                                AppRadius.card,
                              ),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'ORDER SUMMARY',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.badge.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (checkoutController.isLoadingPreview)
                                      const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.black,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _summaryRow('Subtotal', subtotal.toCurrency()),
                                const SizedBox(height: 8),
                                _summaryRow(
                                  'Estimated Shipping',
                                  subtotal > 0 && shipping == 0
                                      ? 'FREE'
                                      : shipping.toCurrency(),
                                ),
                                if (discount > 0) ...[
                                  const SizedBox(height: 8),
                                  _summaryRow(
                                    promoCode != null && promoCode.isNotEmpty
                                        ? 'Promo ($promoCode)'
                                        : 'Discount',
                                    discount.toDiscountCurrency(),
                                    highlightColor: AppColors.saleRed,
                                  ),
                                ],
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Divider(
                                    color: AppColors.border,
                                    height: 1,
                                  ),
                                ),
                                _summaryRow(
                                  preview != null
                                      ? 'Total Amount'
                                      : 'Estimated Total',
                                  total.toCurrency(),
                                  isTotal: true,
                                ),
                                if (preview != null) ...[
                                  if (preview.estimatedShipDate != null &&
                                      preview
                                          .estimatedShipDate!
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _summaryRow(
                                      'Estimated Ship Date',
                                      DateHelper.formatIso(
                                        preview.estimatedShipDate,
                                      ),
                                    ),
                                  ],
                                  if (preview.refundWindowDays != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Refund window: ${preview.refundWindowDays} days from '
                                      '${paymentMethod == PaymentMethod.cashOnDelivery ? 'delivery' : 'payment'}.'
                                      '${paymentMethod != PaymentMethod.cashOnDelivery && refundSummary.isNotEmpty ? ' $refundSummary' : ''}',
                                      style: AppTypography.bodySmall.copyWith(
                                        fontSize: 11,
                                        color: AppColors.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ] else if (pricingNote.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    pricingNote,
                                    style: AppTypography.bodySmall.copyWith(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (useBackend || activeAddress != null)
                    StickyBottomBar(
                      children: [
                        if (previewError != null && !isPromoError) ...[
                          previewErrorBanner(),
                          const SizedBox(height: 10),
                        ],
                        if (checkoutController.placeOrderError != null) ...[
                          _errorBanner(
                            checkoutController.placeOrderError!,
                            actionLabel: checkoutController.isConflictError
                                ? 'REFRESH PREVIEW'
                                : null,
                            onAction: checkoutController.isConflictError
                                ? () => _maybeRequestPreview(
                                    deps,
                                    activeAddress,
                                    force: true,
                                  )
                                : null,
                          ),
                          const SizedBox(height: 10),
                        ],
                        AppButton(
                          text: activeAddress == null
                              ? 'SELECT SHIPPING ADDRESS'
                              : paymentMethod == null
                              ? 'CHOOSE A PAYMENT METHOD'
                              : 'PLACE ORDER • ${total.toCurrency()}',
                          isLoading: checkoutController.isPlacingOrder,
                          onPressed: (activeAddress == null || canPlaceOrder)
                              ? () => _handlePlaceOrder(deps, activeAddress)
                              : null,
                        ),
                      ],
                    )
                  else
                    SizedBox(height: MediaQuery.paddingOf(context).bottom),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: AppTypography.badge.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.0,
        color: AppColors.textSecondary,
      ),
    );
  }

  /// A section that opens when its title is tapped.
  Widget _disclosure({
    required String title,
    required bool isExpanded,
    required VoidCallback onTap,
    required List<Widget> children,
    String? summary,
    Widget? collapsed,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: isExpanded,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Expanded(child: _sectionTitle(title)),
                  if (summary != null && !isExpanded)
                    Flexible(
                      child: Text(
                        summary,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall,
                      ),
                    ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isExpanded)
          ...children
        else if (collapsed != null)
          // The title above already opens the section for screen readers.
          GestureDetector(
            onTap: onTap,
            excludeFromSemantics: true,
            child: collapsed,
          ),
        if (isExpanded) const SizedBox(height: 10),
        if (!isExpanded && collapsed == null) const Divider(height: 1),
      ],
    );
  }

  Widget _buildItemStrip(List<_CheckoutItemTileData> items) {
    final hidden = items.length - 4;
    return Row(
      spacing: AppSpacing.sm,
      children: [
        for (final item in items.take(4))
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: SizedBox(
              width: 48,
              height: 64,
              child: AppImage(imagePath: item.imageUrl),
            ),
          ),
        if (hidden > 0) Text('+$hidden more', style: AppTypography.bodySmall),
      ],
    );
  }

  Widget _buildPromoRow(AppDependencies deps, UserAddress? activeAddress) {
    return Row(
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: TextField(
                controller: _promoController,
                textCapitalization: TextCapitalization.characters,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Enter promo code',
                  hintStyle: AppTypography.bodySmall.copyWith(
                    color: AppColors.placeholder,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 44,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.black,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            ),
            onPressed: () => _applyPromo(deps, activeAddress),
            child: Text(
              'APPLY',
              style: AppTypography.badge.copyWith(
                color: AppColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        if (_appliedPromoCode != null) ...[
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: AppColors.alertRed),
            tooltip: 'Remove Promo',
            onPressed: () => _clearPromo(deps, activeAddress),
          ),
        ],
      ],
    );
  }

  Widget _buildOrderItemCard(_CheckoutItemTileData item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: SizedBox(
              width: 56,
              height: 72,
              child: AppImage(imagePath: item.imageUrl, fit: BoxFit.cover),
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
                const SizedBox(height: 4),
                Text(
                  item.subtitle,
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(item.lineTotal.toCurrency(), style: AppTypography.price()),
        ],
      ),
    );
  }

  Widget _errorBanner(
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.alertRed.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.alertRed.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.alertRed,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: onAction,
              child: Text(
                actionLabel,
                style: AppTypography.badge.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.alertRed,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildShippingAddressCard(UserAddress? address) {
    if (address == null) {
      final addresses = AppScope.of(context).addressController;
      final failedToLoad =
          !addresses.hasLoaded && addresses.errorMessage != null;
      return Container(
        width: double.infinity,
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
              addresses.isLoading
                  ? 'Loading your addresses...'
                  : failedToLoad
                  ? 'Unable to load your addresses.'
                  : 'No shipping address selected',
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            AppButton.outlined(
              text: failedToLoad ? 'RETRY' : 'SELECT OR ADD ADDRESS',
              isLoading: addresses.isLoading,
              onPressed: failedToLoad
                  ? () => addresses.loadAddresses(refresh: true)
                  : () => _pickAddress(null),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.location_on_outlined,
              size: 20,
              color: AppColors.black,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      address.label.toUpperCase(),
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (address.isDefault)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.black,
                          borderRadius: BorderRadius.circular(AppRadius.micro),
                        ),
                        child: Text(
                          'DEFAULT',
                          style: AppTypography.badge.copyWith(
                            fontSize: 10,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${address.recipientName} · ${address.phone}',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  address.formattedAddress,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _pickAddress(address),
            child: Text(
              'CHANGE',
              style: AppTypography.badge.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool isTotal = false,
    Color? highlightColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: isTotal
                ? AppTypography.headingSmall.copyWith(fontSize: 14)
                : AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          flex: 0,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTypography.price(
              fontSize: isTotal ? 18 : 13,
              color: highlightColor ?? AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckoutItemTileData {
  final String title;
  final String subtitle;
  final double lineTotal;
  final String imageUrl;

  const _CheckoutItemTileData({
    required this.title,
    required this.subtitle,
    required this.lineTotal,
    required this.imageUrl,
  });
}
