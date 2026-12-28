import 'dart:async';
import 'package:flutter/material.dart';
import '../../controllers/cart_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/currency_helper.dart';
import '../../models/cart_item.dart';
import '../../models/recommendation_models.dart';
import '../../repositories/cart_repository.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_image.dart';
import '../../widgets/min_tap_area.dart';
import '../../widgets/sticky_bottom_bar.dart';
import '../auth/sign_in_screen.dart';
import '../checkout/checkout_screen.dart';
import '../product/product_detail_screen.dart';
import '../wishlist/wishlist_screen.dart';
import 'widgets/bag_empty_state.dart';
import 'widgets/bag_item_card.dart';
import 'widgets/bag_order_summary.dart';
import 'widgets/bag_promo_code_input.dart';

class ShoppingBagScreen extends StatefulWidget {
  final VoidCallback? onNavigateToWishlist;
  final VoidCallback? onBack;
  final bool showBackButton;
  final ScrollController? scrollController;

  const ShoppingBagScreen({
    super.key,
    this.onNavigateToWishlist,
    this.onBack,
    this.showBackButton = true,
    this.scrollController,
  });

  @override
  State<ShoppingBagScreen> createState() => _ShoppingBagScreenState();
}

class _ShoppingBagScreenState extends State<ShoppingBagScreen> {
  final _promoController = TextEditingController();
  bool _didInit = false;
  String? _requestedCrossSellSig;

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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (deps.authController.isLoggedIn &&
            !deps.cartController.hasLoaded &&
            !deps.cartController.isLoading) {
          deps.cartController.ensureLoaded();
        }
      });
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
      // Its bag icon returns here instead of stacking another bag.
      final navigator = Navigator.of(context);
      final bagRoute = ModalRoute.of(context);
      navigator.push(
        MaterialPageRoute(
          builder: (_) => WishlistScreen(
            onNavigateToBag: () {
              // A SnackBar action can outlive that route.
              if (bagRoute?.isActive ?? false) {
                navigator.popUntil((r) => r == bagRoute);
              } else {
                navigator.push(
                  MaterialPageRoute(builder: (_) => const ShoppingBagScreen()),
                );
              }
            },
          ),
        ),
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
          persist: false,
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

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: widget.showBackButton
            ? IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: AppColors.black,
                  size: 20,
                ),
                tooltip: 'Back',
                onPressed: _handleBack,
              )
            : null,
        title: Text(
          'SHOPPING BAG',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 2.0,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          if (widget.showBackButton)
            IconButton(
              icon: const Icon(
                Icons.favorite_border,
                color: AppColors.black,
                size: 24,
              ),
              tooltip: 'Wishlist',
              onPressed: _navigateToWishlist,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          deps.authController,
          deps.cartController,
          deps.recommendationController,
        ]),
        builder: (context, _) {
          if (!deps.authController.isLoggedIn) {
            return SafeArea(top: false, child: _buildGuestPrompt());
          }

          final cart = deps.cartController;
          if (cart.isLoading && cart.items.isEmpty) {
            return Semantics(
              label: 'Loading',
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                itemCount: 3,
                itemBuilder: (_, _) => AppWireframe.listTile(),
              ),
            );
          }

          if (cart.errorMessage != null && cart.items.isEmpty) {
            return SafeArea(
              top: false,
              child: _buildErrorState(
                cart.errorMessage!,
                () => cart.loadCart(refresh: true),
              ),
            );
          }

          final items = cart.items;
          if (items.isEmpty) {
            _requestedCrossSellSig = null;
            return BagEmptyState(onStartShopping: _handleBack);
          }

          final bagSeedSig =
              (items
                      .map((i) => i.productId)
                      .where((id) => id > 0)
                      .toSet()
                      .toList()
                    ..sort())
                  .join(',');
          if (deps.canFetchRecommendations &&
              bagSeedSig.isNotEmpty &&
              _requestedCrossSellSig != bagSeedSig) {
            _requestedCrossSellSig = bagSeedSig;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              unawaited(deps.recommendationController.loadCartCrossSell());
            });
          }

          final crossSellFeed = deps.recommendationController.cartCrossSellFeed;

          return Scaffold(
            backgroundColor: Colors.transparent,
            // On the tab, the items scroll behind the floating glass.
            extendBody: !widget.showBackButton,
            bottomNavigationBar: _buildCheckoutBar(cart),
            body: Builder(
              builder: (context) => RefreshIndicator(
                color: AppColors.black,
                onRefresh: () => cart.loadCart(refresh: true),
                child: SingleChildScrollView(
                  controller: widget.scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom + 24,
                  ),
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
                              cart.errorMessage ??
                                  'Unable to update selection.',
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
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProductDetailScreen(
                                  product: item.toProduct(),
                                  keepInitialSelection: true,
                                ),
                              ),
                            ),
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
                              // Overlapping updates could settle on the wrong one.
                              if (cart.isMutating) return;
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
                          freeShippingThreshold: cart.freeShippingThreshold,
                          pricingNote: cart.cart.pricingNote,
                        ),
                      ),
                      if (crossSellFeed.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        _buildCrossSellSection(deps, crossSellFeed),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCheckoutBar(CartController cart) {
    final hasSelection = cart.selectedLineItemCount > 0;
    final isBlocked = cart.cart.hasUnavailableSelectedItem;
    return StickyBottomBar(
      floating: !widget.showBackButton,
      children: [
        if (isBlocked) ...[
          _barNotice(
            'Some selected items are unavailable or low in stock. '
            'Change or unselect them to check out.',
          ),
          const SizedBox(height: 8),
        ],
        // The promo field is usually scrolled out of view here.
        if (cart.wasPromoDropped) ...[
          _barNotice(cart.promoFeedbackMessage!),
          const SizedBox(height: 8),
        ],
        AppButton(
          text: hasSelection
              ? 'PROCEED TO CHECKOUT • ${cart.estimatedTotal.toCurrency()}'
              : 'SELECT ITEMS TO CHECKOUT',
          // The total is only right once the server has answered.
          isLoading: cart.isMutating,
          onPressed: hasSelection && !isBlocked
              ? () => _handleCheckout(promoCode: cart.appliedPromo?.code)
              : null,
        ),
      ],
    );
  }

  /// Dark text, because red is too faint on glass over a dark photo.
  Widget _barNotice(String message) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.sm,
    children: [
      const Icon(Icons.error_outline, size: 18, color: AppColors.saleRed),
      Expanded(
        child: Text(
          message,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
  );

  Widget _buildSelectAllHeader({
    required bool isAllSelected,
    required int selectedCount,
    required int totalCount,
    required VoidCallback onToggleSelectAll,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Semantics(
            container: true,
            checked: isAllSelected,
            child: InkWell(
              onTap: onToggleSelectAll,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: MinTapArea(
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
                        borderRadius: BorderRadius.circular(AppRadius.micro),
                        border: Border.all(
                          color: isAllSelected
                              ? AppColors.black
                              : AppColors.placeholder,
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
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$selectedCount OF $totalCount SELECTED',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: AppTypography.bodySmall.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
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

  Widget _buildCrossSellSection(AppDependencies deps, RecommendationFeed feed) {
    if (deps.canFetchRecommendations) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        for (var i = 0; i < feed.items.length; i++) {
          unawaited(
            deps.recommendationController.trackImpression(
              surface: RecommendationSurface.bagCrossSell,
              item: feed.items[i],
              position: i,
            ),
          );
        }
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'COMPLETE YOUR LOOK',
            style: AppTypography.headingSmall.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 268,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: feed.items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final item = feed.items[index];
              final product = item.product;
              return SizedBox(
                width: 154,
                child: InkWell(
                  onTap: () {
                    if (deps.canFetchRecommendations) {
                      unawaited(
                        deps.recommendationController.trackClick(
                          surface: RecommendationSurface.bagCrossSell,
                          item: item,
                          position: index,
                        ),
                      );
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(
                          product: product,
                          sourceSurface: RecommendationSurface.bagCrossSell,
                          sourceStrategy: item.strategy,
                        ),
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            width: double.infinity,
                            height: double.infinity,
                            color: AppColors.surfaceSubtle,
                            child: AppImage(
                              imagePath: product.images.isNotEmpty
                                  ? product.images.first
                                  : '',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (item.reason.isNotEmpty)
                        Text(
                          item.reason,
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      Text(
                        product.brand.toUpperCase(),
                        style: AppTypography.badge.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        product.title,
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.price.toCurrency(),
                        style: AppTypography.badge.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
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
