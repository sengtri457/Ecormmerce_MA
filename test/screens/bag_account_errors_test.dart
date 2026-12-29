import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/auth/new_password_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

const _offline = ApiException(
  statusCode: 0,
  errorCode: 'NETWORK_ERROR',
  message: ApiException.connectionMessage,
);

CartItem _item(String id) => CartItem(
  id: id,
  productId: 101,
  variantId: 'var-$id',
  title: 'Wool Blazer',
  brand: 'ClothesDev',
  price: 120,
  originalPrice: 120,
  color: 'Black',
  size: 'M',
  quantity: 1,
  availableStock: 5,
  imageUrl: '',
);

Future<void> _pump(
  WidgetTester tester,
  FakeAppHarness harness,
  Widget screen,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('bag changes made while one is saving', () {
    late FakeAppHarness harness;

    setUp(() async {
      harness = buildFakeAppHarness(
        signedIn: true,
        initialCartItems: [_item('a'), _item('b')],
      );
      await harness.dependencies.cartController.loadCart(refresh: true);
    });

    test('quick checkbox taps do not flip back', () async {
      final cart = harness.dependencies.cartController;
      final gate = harness.cartRepo.updateItemGate = Completer<void>();
      final first = cart.toggleItemSelection('a', false);
      final second = cart.toggleItemSelection('b', false);
      harness.cartRepo.updateItemGate = null;
      expect(harness.cartRepo.updateItemCalls, 1);

      final shown = <List<bool>>[];
      cart.addListener(
        () => shown.add([for (final i in cart.items) i.isSelected]),
      );
      gate.complete();
      expect(await first && await second, isTrue);
      expect(shown, everyElement([false, false]));
      expect(harness.cartRepo.items.map((i) => i.isSelected), [false, false]);
    });

    test(
      'only the last of many quantity taps is sent after the first',
      () async {
        final cart = harness.dependencies.cartController;
        await Future.wait([
          for (final q in [2, 3, 4, 5]) cart.updateItemQuantity('a', q),
        ]);
        expect(harness.cartRepo.items.first.quantity, 5);
        expect(harness.cartRepo.updateItemCalls, 2);
        expect(cart.isMutating, isFalse);
      },
    );

    test('a failed change goes back to what the server has', () async {
      final cart = harness.dependencies.cartController;
      harness.cartRepo.updateItemError = _offline;
      final results = await Future.wait([
        cart.updateItemQuantity('a', 2),
        cart.updateItemQuantity('a', 3),
      ]);
      expect(results.last, isFalse);
      expect(cart.items.first.quantity, 1);
      expect(cart.errorMessage, ApiException.connectionMessage);
    });
  });

  testWidgets('a reset link opens the new password form and saves it', (
    tester,
  ) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const MainNavScreen());

    harness.authRepo.openResetLink();
    await tester.pumpAndSettle();
    expect(find.byType(NewPasswordScreen), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'newpass123');
    await tester.enterText(fields.at(1), 'different1');
    await tester.tap(find.text('SAVE PASSWORD'));
    await tester.pumpAndSettle();
    expect(harness.authRepo.newPassword, isNull);

    await tester.enterText(fields.at(1), 'newpass123');
    await tester.tap(find.text('SAVE PASSWORD'));
    await tester.pumpAndSettle();
    expect(harness.authRepo.newPassword, 'newpass123');
    expect(find.byType(NewPasswordScreen), findsNothing);
    expect(find.text('Password changed. You are signed in.'), findsOneWidget);
  });

  testWidgets('an expired reset link says so', (tester) async {
    final harness = buildFakeAppHarness();
    await _pump(tester, harness, const MainNavScreen());

    harness.authRepo.openExpiredLink();
    await tester.pumpAndSettle();
    expect(find.textContaining('This link has expired'), findsOneWidget);
    expect(find.byType(NewPasswordScreen), findsNothing);
  });

  testWidgets('a failed next page waits for RETRY', (tester) async {
    final product = defaultFakeProducts().first;
    final harness = buildFakeAppHarness(
      products: [for (var i = 0; i < 8; i++) product],
    );
    harness.catalogRepo.hasNextPage = true;
    await _pump(
      tester,
      harness,
      const ProductListScreen(categorySlug: 'all', categoryTitle: 'All'),
    );

    harness.catalogRepo.failProducts = true;
    final before = harness.catalogRepo.productRequests;
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
    }
    expect(harness.catalogRepo.productRequests, before + 1);
    expect(find.text('Service unavailable'), findsOneWidget);

    harness.catalogRepo
      ..failProducts = false
      ..hasNextPage = false;
    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();
    expect(harness.catalogRepo.productRequests, before + 2);
    expect(find.text('RETRY'), findsNothing);
  });

  testWidgets('an order that fails to refresh says it may be old', (
    tester,
  ) async {
    final harness = buildFakeAppHarness(signedIn: true);
    harness.orderRepo.putOrder(
      OrderDetail(
        orderId: 'o-1',
        orderNumber: 'MA-0001',
        status: OrderStatus.paid,
        createdAt: DateTime.now(),
        subtotal: 100,
        shippingFee: 0,
        discountAmount: 0,
        totalAmount: 100,
      ),
    );
    await _pump(tester, harness, const OrderDetailScreen(orderId: 'o-1'));
    expect(find.textContaining('may be out of date'), findsNothing);

    harness.orderRepo.failDetail = true;
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('may be out of date'), findsOneWidget);

    harness.orderRepo.failDetail = false;
    await tester.tap(find.text('RETRY'));
    await tester.pumpAndSettle();
    expect(find.textContaining('may be out of date'), findsNothing);
  });

  testWidgets('a lost connection is not called out of stock', (tester) async {
    final harness = buildFakeAppHarness(
      signedIn: true,
      initialWishlistItems: [
        WishlistItem.fromProduct(defaultFakeProducts().first),
      ],
    );
    harness.cartRepo.addItemError = _offline;
    await _pump(tester, harness, const MainNavScreen());
    await tester.tap(find.byTooltip('Wishlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SELECT ALL'));
    await tester.pump();
    await tester.tap(find.text('ADD (1) TO BAG'));
    await tester.pumpAndSettle();
    expect(find.text(ApiException.connectionMessage), findsOneWidget);
    expect(find.textContaining('out of stock'), findsNothing);
  });
}
