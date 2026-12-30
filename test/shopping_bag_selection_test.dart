import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_app_dependencies.dart';

void main() {
  group('Shopping Bag Selection & Calculation Logic Tests', () {
    late FakeAppHarness harness;

    setUp(() async {
      harness = buildFakeAppHarness(
        signedIn: true,
        initialCartItems: [
          CartItem(
            id: 'test_1',
            productId: 1,
            variantId: 'var-1',
            title: 'Radical Graphic Oversized T-Shirt',
            brand: 'MA STUDIO',
            price: 45.0,
            originalPrice: 65.0,
            color: 'Black',
            size: 'S',
            quantity: 2, // $90
            imageUrl: '',
            isSelected: true,
          ),
          CartItem(
            id: 'test_2',
            productId: 2,
            variantId: 'var-2',
            title: 'Structured Oversized Wool Blazer',
            brand: 'MA STUDIO',
            price: 289.0,
            originalPrice: 350.0,
            color: 'Noir',
            size: 'XS',
            quantity: 1, // $289
            imageUrl: '',
            isSelected: true,
          ),
        ],
      );
      await harness.dependencies.authController.restoreSession();
      await harness.dependencies.cartController.loadCart(refresh: true);
      await harness.dependencies.cartController.validatePromo('FIRST20');
    });

    test('Both items selected calculates full total', () {
      final cart = harness.dependencies.cartController;
      expect(cart.selectedLineItemCount, 2);
      expect(cart.isAllSelected, isTrue);
      // 90 + 289 = 379 (free shipping >= $100), promo FIRST20 = -$20 -> $359
      expect(cart.estimatedSubtotal, 379.0);
      expect(cart.estimatedShippingFee, 0.0);
      expect(cart.discountAmount, 20.0);
      expect(cart.estimatedTotal, 359.0);
    });

    test('Unselecting one item recalculates subtotal and keeps the promo', () async {
      final cart = harness.dependencies.cartController;
      await cart.toggleItemSelection('test_2', false);
      // The promo is checked again for the new subtotal.
      await pumpEventQueue();

      expect(cart.selectedLineItemCount, 1);
      expect(cart.isAllSelected, isFalse);
      // Only item 1: 45 * 2 = $90 (+ $2.50 shipping under $100, - $20 promo)
      expect(cart.estimatedSubtotal, 90.0);
      expect(cart.estimatedShippingFee, 2.5);
      expect(cart.discountAmount, 20.0);
      expect(cart.estimatedTotal, 72.5);
    });

    test('Unselecting all items sets subtotal, shipping fee, and total to 0', () async {
      final cart = harness.dependencies.cartController;
      await cart.selectAll(false);

      expect(cart.selectedLineItemCount, 0);
      expect(cart.isAllSelected, isFalse);
      expect(cart.estimatedSubtotal, 0.0);
      expect(cart.estimatedShippingFee, 0.0);
      expect(cart.discountAmount, 0.0);
      expect(cart.estimatedTotal, 0.0);
    });

    test('Selecting all items restores full selection', () async {
      final cart = harness.dependencies.cartController;
      await cart.selectAll(false);
      expect(cart.selectedLineItemCount, 0);

      await cart.selectAll(true);
      expect(cart.selectedLineItemCount, 2);
      expect(cart.estimatedSubtotal, 379.0);
    });

    testWidgets('ShoppingBagScreen displays correct calculations when toggling checkboxes', (
      tester,
    ) async {
      final cart = harness.dependencies.cartController;

      await tester.pumpWidget(
        AppScope(
          dependencies: harness.dependencies,
          child: const MaterialApp(home: ShoppingBagScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Subtotal'), findsOneWidget);
      expect(find.text('\$379.00'), findsOneWidget);
      expect(find.text('Proceed to checkout · \$359.00'), findsOneWidget);
      expect(find.byIcon(Icons.check), findsNWidgets(3));

      await cart.toggleItemSelection('test_2', false);
      await tester.pumpAndSettle();

      expect(find.text('\$90.00'), findsWidgets);
      expect(find.text('Proceed to checkout · \$72.50'), findsOneWidget);
      expect(find.text('1 of 2 selected'), findsOneWidget);

      await cart.selectAll(false);
      await tester.pumpAndSettle();

      expect(find.text('0 of 2 selected'), findsOneWidget);
      expect(find.text('Select items to checkout'), findsOneWidget);
      expect(find.text('\$0.00'), findsWidgets);
    });
  });
}
