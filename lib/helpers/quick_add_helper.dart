import 'package:flutter/material.dart';
import '../core/di/app_scope.dart';
import '../models/product.dart';
import '../screens/auth/sign_in_screen.dart';
import '../screens/bag/shopping_bag_screen.dart';
import '../screens/wishlist/widgets/size_picker_bottom_sheet.dart';
import 'app_colors.dart';

class QuickAddHelper {
  const QuickAddHelper._();

  /// Lets the shopper pick a size and adds it to the bag without leaving the
  /// product list.
  static Future<void> open(BuildContext context, Product product) async {
    final deps = AppScope.of(context);
    if (!deps.authController.isLoggedIn) {
      final signedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => const SignInScreen(returnOnSuccess: true),
        ),
      );
      if (signedIn != true || !context.mounted) return;
    }

    var detail = product;
    if (!detail.hasVariants) {
      // List responses leave out the sizes and their stock.
      try {
        detail = await deps.catalogRepository.getProductById(product.id);
      } catch (_) {
        detail = product;
      }
      if (!context.mounted) return;
    }
    if (!detail.hasVariants) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to load sizes. Please try again.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    final navigator = Navigator.of(context);
    final available = detail.variants.where((v) => v.inStock).firstOrNull;
    await SizePickerBottomSheet.showForVariant(
      context,
      product: detail,
      initialSize: available?.size,
      initialColor: available?.colorName,
      addToBagOnConfirm: true,
      requireInStock: true,
      onGoToBag: () => navigator.push(
        MaterialPageRoute(builder: (_) => const ShoppingBagScreen()),
      ),
    );
  }
}
