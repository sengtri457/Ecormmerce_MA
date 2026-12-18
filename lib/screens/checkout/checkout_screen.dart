import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/cart_item.dart';
import '../../services/mock_data_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_image.dart';

class CheckoutScreen extends StatelessWidget {
  final String? initialPromoCode;

  const CheckoutScreen({super.key, this.initialPromoCode});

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
          mockService,
        ]),
        builder: (context, _) {
          final useBackend = deps.authController.isLoggedIn &&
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
              ? (cartController.appliedPromo?.code ?? initialPromoCode)
              : initialPromoCode;
          final pricingNote = useBackend ? cartController.cart.pricingNote : '';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                    'Shipping address selection, authoritative checkout preview, and Bakong KHQR payment will be completed in the upcoming checkout milestone.',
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
