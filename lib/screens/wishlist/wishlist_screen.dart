import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../controllers/wishlist_controller.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/product.dart';
import '../../models/wishlist_item.dart';
import '../../repositories/wishlist_repository.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/app_button.dart';
import '../../widgets/min_tap_area.dart';
import '../../widgets/sticky_bottom_bar.dart';
import '../auth/sign_in_screen.dart';
import '../bag/shopping_bag_screen.dart';
import '../product/product_detail_screen.dart';
import 'widgets/size_picker_bottom_sheet.dart';
import 'widgets/wishlist_item_card.dart';

class WishlistScreen extends StatefulWidget {
  final VoidCallback? onNavigateToBag;
  final VoidCallback? onBack;
  final bool showBackButton;
  final ScrollController? scrollController;
  final Future<void> Function(
    WishlistItem item,
    ProductVariant? variant,
    String color,
    String size,
  )?
  onAddVariantToBag;

  const WishlistScreen({
    super.key,
    this.onNavigateToBag,
    this.onBack,
    this.showBackButton = true,
    this.scrollController,
    this.onAddVariantToBag,
  });

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  late final ScrollController _scrollController =
      widget.scrollController ?? ScrollController();
  final Map<int, SelectedVariantResult> _selectedVariants = {};
  final Set<int> _selectedItemIds = {};
  bool _didInit = false;
  bool _isBulkAdding = false;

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
    if (deps.authController.isLoggedIn &&
        !deps.wishlistController.hasLoaded &&
        !deps.wishlistController.isLoading &&
        (deps.wishlistRepository is! RemoteWishlistRepository ||
            deps.config.hasSupabaseConfig)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (deps.authController.isLoggedIn &&
            !deps.wishlistController.hasLoaded &&
            !deps.wishlistController.isLoading) {
          deps.wishlistController.ensureLoaded();
        }
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 240) {
      AppScope.of(context).wishlistController.loadMore();
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    if (widget.scrollController == null) _scrollController.dispose();
    super.dispose();
  }

  void _navigateToBag() {
    if (widget.onNavigateToBag != null) {
      widget.onNavigateToBag!();
    } else {
      // Its wishlist icon returns here instead of stacking another wishlist.
      final navigator = Navigator.of(context);
      final wishlistRoute = ModalRoute.of(context);
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ShoppingBagScreen(
            onNavigateToWishlist: () {
              // A SnackBar action can outlive that route.
              if (wishlistRoute?.isActive ?? false) {
                navigator.popUntil((r) => r == wishlistRoute);
              } else {
                navigator.push(
                  MaterialPageRoute(builder: (_) => const WishlistScreen()),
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

  Future<void> _signInToWishlist() async {
    final deps = AppScope.of(context);
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const SignInScreen(returnOnSuccess: true),
      ),
    );
    if (signedIn == true && mounted) {
      await deps.wishlistController.loadWishlist(refresh: true);
    }
  }

  ProductVariant? _resolveVariantForItem(WishlistItem item) {
    final selection = _selectedVariants[item.productId];
    return selection?.variant ??
        item.resolveVariant(size: selection?.size, colorName: selection?.color);
  }

  Future<bool> _dispatchAddToBag(WishlistItem item) async {
    final selection = _selectedVariants[item.productId];
    final variant = _resolveVariantForItem(item);

    if (item.variants.isNotEmpty && (variant == null || !variant.inStock)) {
      return false;
    }

    final size =
        variant?.size ??
        selection?.size ??
        (item.availableSizes.isNotEmpty ? item.availableSizes.first : 'M');
    final color =
        variant?.colorName ??
        selection?.color ??
        (item.availableColors.isNotEmpty
            ? item.availableColors.first.name
            : 'Standard');

    if (widget.onAddVariantToBag != null) {
      await widget.onAddVariantToBag!(item, variant, color, size);
      return true;
    }

    final deps = AppScope.of(context);
    if (!deps.authController.isLoggedIn ||
        variant == null ||
        variant.id.isEmpty) {
      return false;
    }

    return deps.cartController.addItem(variantId: variant.id, quantity: 1);
  }

  Future<void> _moveToBag(WishlistItem item) async {
    HapticFeedback.lightImpact();
    final deps = AppScope.of(context);
    final added = await _dispatchAddToBag(item);
    if (!mounted) return;
    if (!added) {
      final variant = _resolveVariantForItem(item);
      final isOos =
          item.variants.isNotEmpty && (variant == null || !variant.inStock);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isOos
                  ? 'Selected size/color is currently out of stock.'
                  : (deps.cartController.errorMessage ??
                        'Unable to add item to bag.'),
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.alertRed,
          ),
        );
      return;
    }

    final variant = _resolveVariantForItem(item);
    final size =
        variant?.size ??
        _selectedVariants[item.productId]?.size ??
        (item.availableSizes.isNotEmpty ? item.availableSizes.first : 'M');

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Added "${item.title}" ($size) to bag',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.black,
          persist: false,
          action: SnackBarAction(
            label: 'GO TO BAG',
            textColor: AppColors.white,
            onPressed: _navigateToBag,
          ),
        ),
      );
  }

  Future<void> _addSelectedToBag(List<WishlistItem> items) async {
    if (_isBulkAdding) return;
    HapticFeedback.lightImpact();
    final selected = items
        .where((item) => _selectedItemIds.contains(item.productId))
        .toList();
    final targets = selected.isEmpty ? items : selected;

    int addedCount = 0;
    int skippedCount = 0;
    setState(() => _isBulkAdding = true);
    try {
      for (final item in targets) {
        final ok = await _dispatchAddToBag(item);
        if (ok) {
          addedCount++;
        } else {
          skippedCount++;
        }
      }
    } finally {
      if (mounted) setState(() => _isBulkAdding = false);
    }

    if (!mounted) return;
    final String message;
    if (addedCount == 0 && skippedCount > 0) {
      message = 'Selected items are currently out of stock.';
    } else if (skippedCount > 0) {
      message =
          'Added $addedCount item(s) to bag ($skippedCount out of stock skipped)';
    } else {
      message = 'Added $addedCount item(s) to your bag';
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: addedCount == 0
              ? AppColors.alertRed
              : AppColors.black,
          persist: false,
          action: addedCount > 0
              ? SnackBarAction(
                  label: 'GO TO BAG',
                  textColor: AppColors.white,
                  onPressed: _navigateToBag,
                )
              : null,
        ),
      );

    if (selected.isNotEmpty) {
      setState(() {
        _selectedItemIds.clear();
      });
    }
  }

  Future<void> _restoreItem(
    ScaffoldMessengerState messenger,
    WishlistController wishlist,
    WishlistItem item,
  ) async {
    final ok = await wishlist.addProduct(item.toProduct());
    if (ok || !messenger.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(wishlist.errorMessage ?? 'Unable to restore item.'),
        backgroundColor: AppColors.alertRed,
      ),
    );
  }

  void _toggleSelectAll(List<WishlistItem> items) {
    setState(() {
      final currentIds = items.map((p) => p.productId).toSet();
      final selectedCount = _selectedItemIds.intersection(currentIds).length;
      if (selectedCount == items.length && items.isNotEmpty) {
        _selectedItemIds.clear();
      } else {
        _selectedItemIds
          ..clear()
          ..addAll(currentIds);
      }
    });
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
          'WISH LIST',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 2.0,
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          if (widget.showBackButton)
            ListenableBuilder(
              listenable: Listenable.merge([
                deps.authController,
                deps.cartController,
              ]),
              builder: (context, _) {
                final bagCount = deps.authController.isLoggedIn
                    ? deps.cartController.totalQuantity
                    : 0;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.shopping_bag_outlined,
                        color: AppColors.black,
                        size: 24,
                      ),
                      tooltip: 'Shopping Bag',
                      onPressed: _navigateToBag,
                    ),
                    if (bagCount > 0)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppColors.saleRed,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Center(
                            child: Text(
                              '$bagCount',
                              style: AppTypography.badge.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.white,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          deps.authController,
          deps.wishlistController,
          deps.cartController,
        ]),
        builder: (context, _) {
          final bagCount = deps.authController.isLoggedIn
              ? deps.cartController.totalQuantity
              : 0;
          if (!deps.authController.isLoggedIn) {
            return SafeArea(top: false, child: _buildGuestPrompt());
          }

          final wishlist = deps.wishlistController;
          final items = wishlist.items;

          if (wishlist.isLoading && items.isEmpty) {
            return Semantics(
              label: 'Loading',
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                itemCount: 3,
                itemBuilder: (_, _) => AppWireframe.listTile(),
              ),
            );
          }

          if (wishlist.errorMessage != null && items.isEmpty) {
            return SafeArea(
              top: false,
              child: _buildErrorState(
                wishlist.errorMessage!,
                () => wishlist.loadWishlist(refresh: true),
              ),
            );
          }

          if (items.isEmpty) {
            return SafeArea(top: false, child: _buildEmptyState());
          }

          final itemIds = items.map((e) => e.productId).toSet();
          final selectedIds = _selectedItemIds.intersection(itemIds);
          final isAllSelected = selectedIds.length == items.length;

          return Scaffold(
            backgroundColor: Colors.transparent,
            // On the tab, the list scrolls behind the floating glass.
            extendBody: !widget.showBackButton,
            bottomNavigationBar: StickyBottomBar(
              floating: !widget.showBackButton,
              children: [
                Row(
                  children: [
                    if (selectedIds.isNotEmpty) ...[
                      Expanded(
                        child: AppButton(
                          text: 'ADD (${selectedIds.length}) TO BAG',
                          variant: AppButtonVariant.primary,
                          isLoading: _isBulkAdding,
                          onPressed: () => _addSelectedToBag(items),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppButton(
                          text: bagCount > 0
                              ? 'GO TO BAG ($bagCount)'
                              : 'GO TO BAG',
                          variant: AppButtonVariant.outlined,
                          onPressed: _navigateToBag,
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: AppButton(
                          text: bagCount > 0
                              ? 'GO TO BAG ($bagCount)'
                              : 'GO TO BAG',
                          variant: AppButtonVariant.primary,
                          onPressed: _navigateToBag,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            body: Builder(
              builder: (context) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Semantics(
                          container: true,
                          checked: isAllSelected,
                          child: InkWell(
                            onTap: () => _toggleSelectAll(items),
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
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.micro,
                                      ),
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
                            '${selectedIds.length} OF ${items.length} SELECTED',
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
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.black,
                      onRefresh: () => wishlist.loadWishlist(refresh: true),
                      child: ListView.separated(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.only(
                          top: 8,
                          bottom: MediaQuery.paddingOf(context).bottom + 20,
                        ),
                        itemCount:
                            items.length + (wishlist.isLoadingMore ? 1 : 0),
                        separatorBuilder: (_, _) => const Divider(
                          color: AppColors.border,
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                        ),
                        itemBuilder: (context, index) {
                          if (index >= items.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.black,
                                  strokeWidth: 2,
                                ),
                              ),
                            );
                          }

                          final item = items[index];
                          final isSelected = selectedIds.contains(
                            item.productId,
                          );
                          final resolvedVariant = _resolveVariantForItem(item);

                          return WishlistItemCard(
                            item: item,
                            selectedVariant: resolvedVariant,
                            isSelected: isSelected,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ProductDetailScreen(
                                    product: item.toProduct(),
                                  ),
                                ),
                              );
                            },
                            onSelectedChanged: (val) {
                              setState(() {
                                if (val) {
                                  _selectedItemIds.add(item.productId);
                                } else {
                                  _selectedItemIds.remove(item.productId);
                                }
                              });
                            },
                            onVariantSelected: (selection) {
                              setState(() {
                                _selectedVariants[item.productId] = selection;
                              });
                            },
                            onGoToBag: _navigateToBag,
                            onRemove: () async {
                              setState(() {
                                _selectedItemIds.remove(item.productId);
                              });
                              final messenger = ScaffoldMessenger.of(context);
                              final ok = await wishlist.removeProduct(
                                item.productId,
                              );
                              if (!mounted) return;
                              if (!ok) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      wishlist.errorMessage ??
                                          'Unable to remove item from wishlist.',
                                    ),
                                    backgroundColor: AppColors.alertRed,
                                  ),
                                );
                                return;
                              }
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Removed "${item.title}" from wishlist',
                                      style: AppTypography.bodySmall.copyWith(
                                        color: AppColors.white,
                                      ),
                                    ),
                                    backgroundColor: AppColors.black,
                                    persist: false,
                                    action: SnackBarAction(
                                      label: 'UNDO',
                                      textColor: AppColors.white,
                                      onPressed: () => _restoreItem(
                                        messenger,
                                        wishlist,
                                        item,
                                      ),
                                    ),
                                  ),
                                );
                            },
                            onMoveToBag: () => _moveToBag(item),
                          );
                        },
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
                Icons.favorite_border,
                size: 36,
                color: AppColors.placeholder,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'SIGN IN TO VIEW YOUR WISHLIST',
              textAlign: TextAlign.center,
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              'Save your favorite pieces across sessions and devices.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 28),
            AppButton(
              text: 'SIGN IN',
              variant: AppButtonVariant.primary,
              onPressed: _signInToWishlist,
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
              'UNABLE TO LOAD WISHLIST',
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

  Widget _buildEmptyState() {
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
                Icons.favorite_border,
                size: 36,
                color: AppColors.placeholder,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'YOUR WISHLIST IS EMPTY',
              style: AppTypography.headingMedium.copyWith(letterSpacing: 1.0),
            ),
            const SizedBox(height: 8),
            Text(
              'Save your favorite pieces here to view or purchase them later.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 28),
            AppButton(
              text: 'EXPLORE COLLECTIONS',
              variant: AppButtonVariant.primary,
              onPressed: _handleBack,
            ),
          ],
        ),
      ),
    );
  }
}
