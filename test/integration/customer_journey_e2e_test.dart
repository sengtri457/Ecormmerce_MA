import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/payment/payment_success_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/profile/edit_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/refunds/refund_request_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khqr_sdk/khqr_sdk.dart';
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

      // 2. The size sheet starts on in-stock 'M'; guest signs in
      await tester.tap(find.textContaining('Add to bag'));
      await tester.pumpAndSettle();
      expect(find.text('Only 5 left'), findsOneWidget);
      await tester.tap(find.text('Add to bag'));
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
      expect(find.text('Structured Wool Blazer'), findsWidgets);

      await tester.ensureVisible(find.byType(TextField).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'FIRST20');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Proceed to checkout · \$100.00'), findsOneWidget);

      // 5. Navigate to CheckoutScreen and verify authoritative preview + ship date
      await tester.ensureVisible(find.text('Proceed to checkout · \$100.00'));
      await tester.tap(find.text('Proceed to checkout · \$100.00'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutScreen), findsOneWidget);
      expect(find.text('Estimated ship date'), findsOneWidget);
      expect(find.text('Dec 23, 2026'), findsOneWidget);

      // 6. Place idempotent order -> KhqrPaymentScreen
      await tester.ensureVisible(find.text('Place order · \$100.00'));
      await tester.tap(find.text('Place order · \$100.00'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(KhqrPaymentScreen), findsOneWidget);
      expect(find.byType(KhqrCardWidget), findsOneWidget);

      // 7. Verify KHQR payment -> PaymentSuccessScreen (no GPS/courier tracking)
      await tester.ensureVisible(find.text('Check payment status'));
      await tester.tap(find.text('Check payment status'));
      await tester.pumpAndSettle();
      expect(find.byType(PaymentSuccessScreen), findsOneWidget);
      expect(find.text('Payment successful'), findsOneWidget);
      expect(find.text('Estimated Ship Date: Dec 23, 2026'), findsOneWidget);
      expect(find.textContaining('GPS'), findsNothing);
      expect(find.textContaining('courier'), findsNothing);

      // 8. Open OrderDetailScreen -> Request Refund
      await tester.ensureVisible(find.text('View order details'));
      await tester.tap(find.text('View order details'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(find.text('Request refund'), findsOneWidget);

      await tester.ensureVisible(find.text('Request refund'));
      await tester.tap(find.text('Request refund'));
      await tester.pumpAndSettle();
      expect(find.byType(RefundRequestScreen), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'Need a different size',
      );
      await tester.enterText(find.byType(TextFormField).last, 'dara@bkrt');
      await tester.tap(find.text('Submit refund request'));
      await tester.pumpAndSettle();
      expect(find.text('Requested'), findsOneWidget);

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
      expect(find.text('Chan Lina'), findsOneWidget);
      expect(find.text('Payment Methods'), findsNothing);
      expect(find.text('Notifications'), findsNothing);

      await tester.ensureVisible(find.text('Personal information'));
      await tester.tap(find.text('Personal information'));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, 'Chan Dara');
      await tester.ensureVisible(find.text('Save changes'));
      await tester.tap(find.text('Save changes'));
      await tester.pumpAndSettle();
      expect(find.text('Chan Dara'), findsOneWidget);
    },
  );

  testWidgets(
    'Journey 2 E2E: UI Sign In -> Nav badges -> Checkout -> Leave KHQR unpaid -> Order History -> Cancel -> Log Out wipes session',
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

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: MainNavScreen()),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Account tab as guest and sign in through the UI
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in required'), findsOneWidget);

      await tester.tap(find.text('Sign in').last);
      await tester.pumpAndSettle();
      expect(find.byType(SignInScreen), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'customer@ma-atelier.test',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.tap(find.text('Sign in').last);
      await tester.pumpAndSettle();

      expect(deps.authController.isLoggedIn, isTrue);
      expect(find.text('Chan Lina'), findsOneWidget);

      // 2. Populate cart & wishlist and confirm nav bar badges update
      await deps.cartController.addItem(variantId: 'var-101-m', quantity: 1);
      await deps.wishlistController.toggleFavorite(
        harness.catalogRepo.products.first,
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(GlassFloatingNavBar),
          matching: find.text('1'),
        ),
        findsNWidgets(2),
      );

      // 3. Bag -> Checkout -> Place Order -> leave KHQR unpaid
      await tester.tap(find.byTooltip('Bag'));
      await tester.pumpAndSettle();
      expect(find.text('Structured Wool Blazer'), findsWidgets);

      await tester.ensureVisible(find.textContaining('Proceed to checkout'));
      await tester.tap(find.textContaining('Proceed to checkout'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutScreen), findsOneWidget);

      await tester.ensureVisible(find.textContaining('Place order ·'));
      await tester.tap(find.textContaining('Place order ·'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(KhqrPaymentScreen), findsOneWidget);

      await tester.ensureVisible(find.text('Pay later & return to store'));
      await tester.tap(find.text('Pay later & return to store'));
      await tester.pumpAndSettle();
      expect(find.byType(MainNavScreen), findsOneWidget);

      // 4. Open Order History -> Pending Order -> Cancel with reason
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Order history'));
      await tester.tap(find.text('Order history'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderHistoryScreen), findsOneWidget);

      final pendingOrder = harness.orderRepo.orders.values.single;
      expect(find.text(pendingOrder.orderNumber), findsOneWidget);
      await tester.tap(find.text(pendingOrder.orderNumber));
      await tester.pumpAndSettle();

      expect(find.byType(OrderDetailScreen), findsOneWidget);
      expect(find.text('Pay now'), findsOneWidget);
      expect(find.text('Cancel order'), findsOneWidget);

      await tester.ensureVisible(find.text('Cancel order').last);
      await tester.tap(find.text('Cancel order').last);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, 'Changed my mind');
      await tester.tap(find.text('Cancel order').last);
      await tester.pumpAndSettle();

      expect(find.text('Order cancelled'), findsOneWidget);
      expect(find.text('Pay now'), findsNothing);
      expect(find.text('Cancel order'), findsNothing);

      // 5. Return to Account -> Log Out -> verify all user-scoped state wiped
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new).first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Log out'));
      await tester.tap(find.text('Log out'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Log out'));
      await tester.pumpAndSettle();

      expect(deps.authController.isLoggedIn, isFalse);
      expect(deps.cartController.items, isEmpty);
      expect(deps.wishlistController.items, isEmpty);
      expect(deps.addressController.addresses, isEmpty);
      expect(find.text('Sign in required'), findsOneWidget);

      await tester.tap(find.byTooltip('Bag'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to view your bag'), findsOneWidget);
    },
  );

  testWidgets(
    'Journey 3 E2E: Corrupted KHQR payload blocks pay/verify and recovers via REGENERATE QR -> Paid',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final harness = buildFakeAppHarness(
        signedIn: true,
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
      harness.paymentRepo.nextQrPayloads.add('CORRUPTED-QR-PAYLOAD');

      final deps = harness.dependencies;
      await deps.storefrontController.bootstrap();
      await deps.addressController.loadAddresses(refresh: true);
      final added = await deps.cartController.addItem(
        variantId: 'var-101-m',
        quantity: 1,
      );
      expect(added, isTrue);

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: ShoppingBagScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.textContaining('Proceed to checkout'));
      await tester.tap(find.textContaining('Proceed to checkout'));
      await tester.pumpAndSettle();
      expect(find.byType(CheckoutScreen), findsOneWidget);

      await tester.ensureVisible(find.textContaining('Place order ·'));
      await tester.tap(find.textContaining('Place order ·'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(KhqrPaymentScreen), findsOneWidget);

      // Corrupted payload shows REGENERATE QR, hides deep link, disables verify
      expect(find.text('Regenerate QR'), findsOneWidget);
      expect(find.text('Open in Bakong'), findsNothing);
      final disabledCheck = tester.widget<AppButton>(
        find.widgetWithText(AppButton, 'Check payment status'),
      );
      expect(disabledCheck.onPressed, isNull);

      // Regenerate valid KHQR -> verify -> PaymentSuccessScreen
      await tester.ensureVisible(find.text('Regenerate QR'));
      await tester.tap(find.text('Regenerate QR'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Regenerate QR'), findsNothing);
      expect(find.text('Open in Bakong'), findsOneWidget);

      await tester.ensureVisible(find.text('Check payment status'));
      await tester.tap(find.text('Check payment status'));
      await tester.pumpAndSettle();

      expect(find.byType(PaymentSuccessScreen), findsOneWidget);
      expect(find.text('Payment successful'), findsOneWidget);
    },
  );
}
