import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/cart_item.dart';
import '../../models/user_profile.dart';
import '../../repositories/address_repository.dart';
import '../../services/mock_data_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_image.dart';
import '../profile/saved_addresses_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final String? initialPromoCode;

  const CheckoutScreen({super.key, this.initialPromoCode});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  UserAddress? _selectedAddress;
  bool _didInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    if (deps.authController.isLoggedIn &&
        !deps.addressController.hasLoaded &&
        !deps.addressController.isLoading &&
        (deps.addressRepository is! RemoteAddressRepository ||
            deps.config.hasSupabaseConfig)) {
      deps.addressController.ensureLoaded();
    }
  }

  Future<void> _pickAddress(UserAddress? activeAddress) async {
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
    }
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

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final cartController = deps.cartController;
    final mockService = MockDataService();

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
          'CHECKOUT',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 2.0,
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          deps.authController,
          cartController,
          deps.addressController,
          mockService,
        ]),
        builder: (context, _) {
          final useBackend =
              deps.authController.isLoggedIn &&
              cartController.items.isNotEmpty;
          final List<CartItem> selectedItems = useBackend
              ? cartController.cart.selectedItems
              : mockService.selectedCartItems;
          final double subtotal = useBackend
              ? cartController.estimatedSubtotal
              : mockService.cartSubtotal;
          final double shipping = useBackend
              ? cartController.estimatedShippingFee
              : mockService.effectiveShippingFee;
          final double discount = useBackend
              ? cartController.discountAmount
              : mockService.effectiveDiscountAmount;
          final double total = useBackend
              ? cartController.estimatedTotal
              : mockService.cartTotal;
          final promoCode = useBackend
              ? (cartController.appliedPromo?.code ?? widget.initialPromoCode)
              : widget.initialPromoCode;
          final pricingNote = useBackend ? cartController.cart.pricingNote : '';
          final activeAddress = _resolveActiveAddress(deps);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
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
                const SizedBox(height: 10),
                _buildShippingAddressCard(activeAddress),
                const SizedBox(height: 20),
                Text(
                  'ORDER ITEMS (${selectedItems.length})',
                  style: AppTypography.badge.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                if (selectedItems.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'No selected items in your shopping bag.',
                      style: AppTypography.bodySmall,
                    ),
                  )
                else
                  ...selectedItems.map(
                    (item) => Container(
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
                              child: AppImage(
                                imagePath: item.imageUrl,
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
                                const SizedBox(height: 4),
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
                    ),
                  ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ESTIMATED SUMMARY',
                        style: AppTypography.badge.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                          color: AppColors.textPrimary,
                        ),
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
                          highlightColor: AppColors.alertRed,
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(color: AppColors.border, height: 1),
                      ),
                      _summaryRow(
                        'Estimated Total',
                        total.toCurrency(),
                        isTotal: true,
                      ),
                      if (pricingNote.isNotEmpty) ...[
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
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    'Authoritative checkout preview and Bakong KHQR payment will be completed in the upcoming checkout milestone.',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AppButton.outlined(
                  text: 'BACK TO SHOPPING BAG',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildShippingAddressCard(UserAddress? address) {
    if (address == null) {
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
              'No shipping address selected',
              style: AppTypography.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            AppButton.outlined(
              text: 'SELECT OR ADD ADDRESS',
              onPressed: () => _pickAddress(null),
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
                        fontWeight: FontWeight.w800,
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
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'DEFAULT',
                          style: AppTypography.badge.copyWith(
                            fontSize: 9,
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
        Text(
          label,
          style: isTotal
              ? AppTypography.headingSmall.copyWith(fontSize: 14)
              : AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
        ),
        Text(
          value,
          style: isTotal
              ? AppTypography.headingSmall.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                )
              : AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: highlightColor ?? AppColors.textPrimary,
                ),
        ),
      ],
    );
  }
}
