import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/payment/payment_success_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/profile/edit_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/refunds/refund_request_screen.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../helpers/fake_app_dependencies.dart';

void main() {
  testWidgets(
    'Full v1 customer journey E2E offline: Browse -> Sign In -> Catalog -> Detail -> Bag + Promo -> Checkout -> KHQR -> Paid -> Order Detail -> Refund -> Profile',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final harness = buildFakeAppHarness(
        signedIn: false,
        initialAddresses: [
          UserAddress(
            id: 'addr-1',
            label: 'Home',
            recipientName: 'Chan Lina',
            phone: '+85512345678',
            isDefault: true,
            street: '123 Norodom Blvd',
            city: 'Phnom Penh',
            country: 'Cambodia',
          ),
        ],
      );
      final deps = harness.dependencies;
      await deps.storefrontController.bootstrap();

      // 1. Guest browses catalog and opens ProductDetailScreen
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(
            key: ValueKey('catalog'),
            home: ProductListScreen(categorySlug: 'all', categoryTitle: 'All'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Structured Wool Blazer'), findsOneWidget);

      await tester.ensureVisible(find.text('Structured Wool Blazer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Structured Wool Blazer'));
      await tester.pumpAndSettle();
      expect(find.byType(ProductDetailScreen), findsOneWidget);

      // 2. Guest opens size picker, selects in-stock variant 'M', and signs in
      await tester.ensureVisible(find.text('SIZE:'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('S').first);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CupertinoPicker), const Offset(0, -44));
      await tester.pumpAndSettle();
      await tester.tap(find.text('SELECT SIZE'));
      await tester.pumpAndSettle();
      expect(find.text('ONLY 5 LEFT'), findsOneWidget);

      await tester.tap(find.text('ADD TO BAG'));
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);

      await deps.authController.signIn(
        email: 'customer@ma-atelier.test',
        password: 'password123',
      );
      await deps.addressController.loadAddresses(refresh: true);
      await deps.cartController.loadCart(refresh: true);
      await deps.wishlistController.loadWishlist(refresh: true);
      expect(deps.authController.isLoggedIn, isTrue);

      // 3. Add variant to bag and verify Wishlist + Bag state
      final added = await deps.cartController.addItem(
        variantId: 'var-101-m',
        quantity: 1,
      );
      expect(added, isTrue);
      await deps.wishlistController.toggleFavorite(
        harness.catalogRepo.products.first,
      );
      expect(deps.wishlistController.count, 1);

      // 4. Open ShoppingBagScreen and apply FIRST20 promo
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(
            key: ValueKey('bag'),
            home: ShoppingBagScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('STRUCTURED WOOL BLAZER'), findsOneWidget);

      await tester.ensureVisible(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'FIRST20');
      await tester.tap(find.text('APPLY'));
      await tester.pumpAndSettle();
      expect(find.text('PROCEED TO CHECKOUT • \$100'), findsOneWidget);

      // 5. Navigate to CheckoutScreen and verify authoritative preview + ship date
      await tester.ensureVisible(find.text('PROCEED TO CHECKOUT • \$100'));
      await tester.tap(find.text('PROCEED TO CHECKOUT • \$100'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(find.text('Estimated Ship Date'), findsOneWidget);
      expect(find.text('2026-12-23'), findsOneWidget);

      // 6. Place idempotent order -> KhqrPaymentScreen
      await tester.ensureVisible(find.text('PLACE ORDER • \$100'));
      await tester.tap(find.text('PLACE ORDER • \$100'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(KhqrPaymentScreen), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);

      // 7. Verify KHQR payment -> PaymentSuccessScreen (no GPS/courier tracking)
      await tester.ensureVisible(find.text('CHECK PAYMENT STATUS'));
      await tester.tap(find.text('CHECK PAYMENT STATUS'));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentSuccessScreen), findsOneWidget);
      expect(find.text('PAYMENT SUCCESSFUL'), findsOneWidget);
      expect(find.text('Estimated Ship Date: 2026-12-23'), findsOneWidget);
      expect(find.textContaining('GPS'), findsNothing);
      expect(find.textContaining('courier'), findsNothing);

      // 8. Open OrderDetailScreen -> Request Refund
      await tester.ensureVisible(find.text('VIEW ORDER DETAILS'));
      await tester.tap(find.text('VIEW ORDER DETAILS'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(find.text('REQUEST REFUND'), findsOneWidget);

      await tester.ensureVisible(find.text('REQUEST REFUND'));
      await tester.tap(find.text('REQUEST REFUND'));
      await tester.pumpAndSettle();
      expect(find.byType(RefundRequestScreen), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Need a different size',
      );
      await tester.tap(find.text('SUBMIT REFUND REQUEST'));
      await tester.pumpAndSettle();
      expect(find.text('REQUESTED'), findsOneWidget);

      // 9. UserProfileScreen -> EditProfileScreen and verify v1 exclusions
      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(
            key: ValueKey('profile'),
            home: UserProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CHAN LINA'), findsOneWidget);
      expect(find.text('Payment Methods'), findsNothing);
      expect(find.text('Notifications'), findsNothing);

      await tester.ensureVisible(find.text('Personal Information'));
      await tester.tap(find.text('Personal Information'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Chan Dara');
      await tester.ensureVisible(find.text('SAVE CHANGES'));
      await tester.tap(find.text('SAVE CHANGES'));
      await tester.pumpAndSettle();
      expect(find.text('CHAN DARA'), findsOneWidget);
    },
  );
}
