import 'package:flutter/material.dart';
import '../../controllers/cart_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/cart_item.dart';
import '../../repositories/cart_repository.dart';
import '../../services/mock_data_service.dart';
import '../../widgets/app_button.dart';
import '../auth/sign_in_screen.dart';
import '../checkout/checkout_screen.dart';
import '../wishlist/wishlist_screen.dart';
import 'widgets/bag_empty_state.dart';
import 'widgets/bag_item_card.dart';
import 'widgets/bag_order_summary.dart';
import 'widgets/bag_promo_code_input.dart';

class ShoppingBagScreen extends StatefulWidget {
  final VoidCallback? onNavigateToWishlist;
  final VoidCallback? onBack;

  const ShoppingBagScreen({super.key, this.onNavigateToWishlist, this.onBack});

  @override
  State<ShoppingBagScreen> createState() => _ShoppingBagScreenState();
}

class _ShoppingBagScreenState extends State<ShoppingBagScreen> {
  final _promoController = TextEditingController();
  bool _didInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    if (deps.authController.isLoggedIn &&
        !deps.cartController.hasLoaded &&
        !deps.cartController.isLoading &&
        (deps.cartRepository is! RemoteCartRepository ||
            deps.config.hasSupabaseConfig)) {
      deps.cartController.ensureLoaded();
    }
  }

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _navigateToWishlist() {
    if (widget.onNavigateToWishlist != null) {
      widget.onNavigateToWishlist!();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const WishlistScreen()),
      );
    }
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }

  Future<void> _signInToBag() async {
    final deps = AppScope.of(context);
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const SignInScreen(returnOnSuccess: true),
      ),
    );
    if (signedIn == true && mounted) {
      await deps.cartController.loadCart(refresh: true);
    }
  }

  void _showRemoveDialog({
    required CartItem item,
    required Future<bool> Function() onConfirmRemove,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        title: Text('REMOVE ITEM', style: AppTypography.headingSmall),
        content: Text(
          'Are you sure you want to remove "${item.title}" from your shopping bag?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'CANCEL',
              style: AppTypography.badge.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.saleRed,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            ),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final cartController = AppScope.of(context).cartController;
              Navigator.pop(ctx);
              final ok = await onConfirmRemove();
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? 'Removed "${item.title}" from your bag'
                          : (cartController.errorMessage ??
                                'Unable to remove item from bag.'),
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                    backgroundColor: ok ? AppColors.black : AppColors.alertRed,
                  ),
                );
            },
            child: Text(
              'REMOVE',
              style: AppTypography.badge.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _moveToWishlistBackend(
    CartController cart,
    CartItem item,
  ) async {
    final ok = await cart.moveItemToWishlist(item.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Moved "${item.title}" to your wishlist'
                : (cart.errorMessage ?? 'Unable to move item to wishlist.'),
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: ok ? AppColors.black : AppColors.alertRed,
          action: ok
              ? SnackBarAction(
                  label: 'VIEW WISHLIST',
                  textColor: AppColors.white,
                  onPressed: _navigateToWishlist,
                )
              : null,
        ),
      );
  }

  void _moveToWishlistLegacy(String cartItemId, String title) {
    MockDataService().moveToWishlist(cartItemId);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Moved "$title" to your wishlist',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.black,
          action: SnackBarAction(
            label: 'VIEW WISHLIST',
            textColor: AppColors.white,
            onPressed: _navigateToWishlist,
          ),
        ),
      );
  }

  Future<void> _handleCheckout({String? promoCode}) async {
    final deps = AppScope.of(context);
    if (!deps.authController.isLoggedIn) {
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const SignInScreen(returnOnSuccess: true),
        ),
      );
      if (loggedIn != true || !mounted) return;
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(initialPromoCode: promoCode),
      ),
    );
  }

  Future<void> _applyPromoBackend(CartController cart) async {
    await cart.validatePromo(_promoController.text);
  }

  void _applyPromoLegacy(MockDataService mockService) {
    final success = mockService.applyPromoCode(_promoController.text);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Promo code "${_promoController.text.trim().toUpperCase()}" applied!'
                : 'Invalid promo code.',
          ),
          backgroundColor: success ? AppColors.black : AppColors.saleRed,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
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
          onPressed: _handleBack,
        ),
        title: Text(
          'SHOPPING BAG',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 2.0,
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.favorite_border,
              color: AppColors.black,
              size: 24,
            ),
            onPressed: _navigateToWishlist,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          deps.authController,
          deps.cartController,
          mockService,
        ]),
        builder: (context, _) {
          final useBackendCart =
              deps.authController.isLoggedIn ||
              deps.cartRepository is! RemoteCartRepository ||
              deps.config.hasSupabaseConfig;

          if (useBackendCart && !deps.authController.isLoggedIn) {
            return _buildGuestPrompt();
          }

          if (!useBackendCart) {
            return _buildLegacyBody(mockService);
          }

          final cart = deps.cartController;
          if (cart.isLoading && cart.items.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppColors.black,
                strokeWidth: 2,
              ),
            );
          }

          if (cart.errorMessage != null && cart.items.isEmpty) {
            return _buildErrorState(
              cart.errorMessage!,
              () => cart.loadCart(refresh: true),
            );
          }

          final items = cart.items;
          if (items.isEmpty) {
            return BagEmptyState(onStartShopping: _handleBack);
          }

          return RefreshIndicator(
            color: AppColors.black,
            onRefresh: () => cart.loadCart(refresh: true),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSelectAllHeader(
                    isAllSelected: cart.isAllSelected,
                    selectedCount: cart.selectedLineItemCount,
                    totalCount: items.length,
                    onToggleSelectAll: () async {
                      final ok = await cart.selectAll(!cart.isAllSelected);
                      if (!ok && context.mounted) {
                        _showErrorSnack(
                          cart.errorMessage ?? 'Unable to update selection.',
                        );
                      }
                    },
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 8, bottom: 16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(
                      color: AppColors.border,
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                    ),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return BagItemCard(
                        item: item,
                        isSelected: item.isSelected,
                        onSelectedChanged: (val) async {
                          final ok = await cart.toggleItemSelection(
                            item.id,
                            val,
                          );
                          if (!ok && context.mounted) {
                            _showErrorSnack(
                              cart.errorMessage ??
                                  'Unable to update item selection.',
                            );
                          }
                        },
                        onQuantityChanged: (newQty) async {
                          final ok = await cart.updateItemQuantity(
                            item.id,
                            newQty,
                          );
                          if (!ok && context.mounted) {
                            _showErrorSnack(
                              cart.errorMessage ??
                                  'Unable to update item quantity.',
                            );
                          }
                        },
                        onRemove: () => _showRemoveDialog(
                          item: item,
                          onConfirmRemove: () => cart.removeItem(item.id),
                        ),
                        onMoveToWishlist: () =>
                            _moveToWishlistBackend(cart, item),
                      );
                    },
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: BagPromoCodeInput(
                      controller: _promoController,
                      onApply: () => _applyPromoBackend(cart),
                      isLoading: cart.isValidatingPromo,
                      appliedCode: cart.appliedPromo?.code,
                      feedbackMessage: cart.promoFeedbackMessage,
                      isError: cart.isPromoError,
                      onClear: () {
                        _promoController.clear();
                        cart.clearPromo();
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: BagOrderSummary(
                      subtotal: cart.estimatedSubtotal,
                      shippingFee: cart.estimatedShippingFee,
                      discountAmount: cart.discountAmount,
                      total: cart.estimatedTotal,
                      selectedCount: cart.selectedLineItemCount,
                      freeShippingThreshold: cart.freeShippingThreshold,
                      pricingNote: cart.cart.pricingNote,
                      onCheckout: () => _handleCheckout(
                        promoCode: cart.appliedPromo?.code,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLegacyBody(MockDataService mockService) {
    final items = mockService.cartItems;
    if (items.isEmpty) {
      return BagEmptyState(onStartShopping: _handleBack);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSelectAllHeader(
            isAllSelected: mockService.isAllCartSelected,
            selectedCount: mockService.selectedCartCount,
            totalCount: items.length,
            onToggleSelectAll: () {
              mockService.selectAllCartItems(!mockService.isAllCartSelected);
            },
          ),
          const Divider(color: AppColors.border, height: 1),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 8, bottom: 16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(
              color: AppColors.border,
              height: 1,
              indent: 16,
              endIndent: 16,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              return BagItemCard(
                item: item,
                isSelected: item.isSelected,
                onSelectedChanged: (val) {
                  mockService.toggleCartItemSelection(item.id, val);
                },
                onQuantityChanged: (newQty) {
                  mockService.setCartQuantity(item.id, newQty);
                },
                onRemove: () => _showRemoveDialog(
                  item: item,
                  onConfirmRemove: () async {
                    mockService.removeFromCart(item.id);
                    return true;
                  },
                ),
                onMoveToWishlist: () =>
                    _moveToWishlistLegacy(item.id, item.title),
              );
            },
          ),
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BagPromoCodeInput(
              controller: _promoController,
              onApply: () => _applyPromoLegacy(mockService),
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BagOrderSummary(
              subtotal: mockService.cartSubtotal,
              shippingFee: mockService.effectiveShippingFee,
              discountAmount: mockService.effectiveDiscountAmount,
              total: mockService.cartTotal,
              selectedCount: mockService.selectedCartCount,
              onCheckout: () => _handleCheckout(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectAllHeader({
    required bool isAllSelected,
    required int selectedCount,
    required int totalCount,
    required VoidCallback onToggleSelectAll,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          InkWell(
            onTap: onToggleSelectAll,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: isAllSelected
                          ? AppColors.black
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: isAllSelected
                            ? AppColors.black
                            : AppColors.borderDark,
                        width: 1.4,
                      ),
                    ),
                    child: isAllSelected
                        ? const Icon(
                            Icons.check,
                            size: 14,
                            color: AppColors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'SELECT ALL',
                    style: AppTypography.badge.copyWith(
                      fontSize: 11,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          Text(
            '$selectedCount OF $totalCount SELECTED',
            style: AppTypography.bodySmall.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGuestPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.surfaceSubtle,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 36,
                color: AppColors.placeholder,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'SIGN IN TO VIEW YOUR BAG',
              textAlign: TextAlign.center,
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              'Sign in to sync your shopping bag, apply promo codes, and proceed to checkout.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 28),
            AppButton(
              text: 'SIGN IN',
              variant: AppButtonVariant.primary,
              onPressed: _signInToBag,
            ),
            const SizedBox(height: 12),
            AppButton.outlined(
              text: 'EXPLORE COLLECTIONS',
              onPressed: _handleBack,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message, VoidCallback onRetry) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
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
              'UNABLE TO LOAD BAG',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(
              text: 'RETRY',
              variant: AppButtonVariant.primary,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }

  void _showErrorSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
  }
}
