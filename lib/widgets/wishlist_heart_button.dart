import 'package:flutter/material.dart';
import '../core/di/app_scope.dart';
import '../helpers/app_colors.dart';
import '../helpers/wishlist_action_helper.dart';
import '../models/product.dart';

/// Saves a product to the wishlist. The heart bounces when a tap changes it.
class WishlistHeartButton extends StatefulWidget {
  final Product product;
  final double discSize;
  final double iconSize;

  const WishlistHeartButton({
    super.key,
    required this.product,
    this.discSize = 32,
    this.iconSize = 17,
  });

  @override
  State<WishlistHeartButton> createState() => _WishlistHeartButtonState();
}

class _WishlistHeartButtonState extends State<WishlistHeartButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );
  late final Animation<double> _scale = TweenSequence([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.22,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.22,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutBack)),
      weight: 60,
    ),
  ]).animate(_bounce);

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  void _toggle() {
    final isSignedIn = AppScope.of(context).authController.isLoggedIn;
    WishlistActionHelper.toggleFavorite(context, widget.product);
    // A guest goes to sign in first, so nothing has changed yet.
    if (isSignedIn && !MediaQuery.disableAnimationsOf(context)) {
      _bounce.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);

    return ListenableBuilder(
      listenable: Listenable.merge([
        deps.authController,
        deps.wishlistController,
      ]),
      builder: (context, _) {
        final isFavorite = deps.wishlistController.isFavorite(
          widget.product.id,
        );
        return Semantics(
          container: true,
          button: true,
          label: isFavorite ? 'Remove from wishlist' : 'Add to wishlist',
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _toggle,
              customBorder: const CircleBorder(),
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: Container(
                    width: widget.discSize,
                    height: widget.discSize,
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.88),
                      shape: BoxShape.circle,
                    ),
                    child: ScaleTransition(
                      scale: _scale,
                      child: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                        size: widget.iconSize,
                        color: isFavorite ? AppColors.saleRed : AppColors.black,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
