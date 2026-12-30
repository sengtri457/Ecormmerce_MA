import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../core/di/app_scope.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/wishlist_action_helper.dart';
import '../models/product.dart';
import 'atelier_glass_surface.dart';

/// Saves a product to the wishlist. The heart bounces when a tap changes it.
class WishlistHeartButton extends StatefulWidget {
  final Product product;
  final double discSize;
  final double iconSize;

  /// Clear, blurred glass for one large photo. Leave it off in lists, where
  /// it is slow.
  final bool useBlur;

  /// Turn it off on a plain bar.
  final bool showDisc;

  const WishlistHeartButton({
    super.key,
    required this.product,
    this.discSize = 32,
    this.iconSize = 17,
    this.useBlur = false,
    this.showDisc = true,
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
        final icon = Center(
          child: ScaleTransition(
            scale: _scale,
            child: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              size: widget.iconSize,
              // Red is too faint on clear glass over a dark photo.
              color: isFavorite && !(widget.useBlur && widget.showDisc)
                  ? AppColors.saleRed
                  : AppColors.black,
            ),
          ),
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
                dimension: math.max(44, widget.discSize),
                child: Center(
                  child: !widget.showDisc
                      ? icon
                      : widget.useBlur
                      ? AtelierGlassSurface(
                          width: widget.discSize,
                          height: widget.discSize,
                          borderRadius: AppRadius.circular,
                          blurSigma: 16,
                          opacity: AtelierGlassSurface.iconOpacity,
                          child: icon,
                        )
                      : AtelierGlassSurface.lightweight(
                          width: widget.discSize,
                          height: widget.discSize,
                          child: icon,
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
