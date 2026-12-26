import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/di/app_scope.dart';
import '../models/product.dart';
import '../screens/auth/sign_in_screen.dart';
import 'app_colors.dart';

class WishlistActionHelper {
  const WishlistActionHelper._();

  static Future<bool> toggleFavorite(
    BuildContext context,
    Product product,
  ) async {
    final deps = AppScope.of(context);
    if (!deps.authController.isLoggedIn) {
      final signedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const SignInScreen(returnOnSuccess: true),
        ),
      );
      if (signedIn != true || !context.mounted) {
        return false;
      }
    }

    HapticFeedback.lightImpact();
    final ok = await deps.wishlistController.toggleFavorite(product);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            deps.wishlistController.errorMessage ??
                'Unable to update wishlist. Please try again.',
          ),
          backgroundColor: AppColors.alertRed,
        ),
      );
    }
    return ok;
  }
}
