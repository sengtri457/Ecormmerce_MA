import 'dart:async';

import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/core/network/api_envelope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/widgets/cancel_order_dialog.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/payment/payment_success_screen.dart';
import 'package:ecormmerce_ma/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khqr_sdk/khqr_sdk.dart';

import '../helpers/fake_app_dependencies.dart';

const _order = OrderDetail(
  orderId: 'ord-1',
  orderNumber: 'MA-20261221-001',
  status: OrderStatus.paymentPending,
  subtotal: 120.0,
  shippingFee: 0.0,
  discountAmount: 12.0,
  totalAmount: 108.0,
  items: [
    CheckoutItemSnapshot(
      variantId: 'var-101-m',
      productId: 101,
      sku: 'SKU-101-M',
      title: 'STRUCTURED WOOL BLAZER',
      brand: 'MA Atelier',
      colorName: 'Black',
      size: 'M',
      unitPrice: 120.0,
      quantity: 1,
      lineTotal: 120.0,
    ),
  ],
);

FakeAppHarness _harness() => buildFakeAppHarness(
  signedIn: true,
  initialOrders: [_order],
  initialCartItems: [
    CartItem(
      id: 'ci-1',
      productId: 101,
      variantId: 'var-101-m',
      title: 'STRUCTURED WOOL BLAZER',
      brand: 'MA Atelier',
      price: 120.0,
      originalPrice: 120.0,
      color: 'Black',
      size: 'M',
      quantity: 1,
      availableStock: 3,
      available: true,
      imageUrl: '',
      isSelected: true,
    ),
  ],
  initialAddresses: [
    UserAddress(
      id: 'addr-1',
      label: 'Home',
      recipientName: 'Chan Lina',
      phone: '+85512345678',
      street: '12 Norodom Blvd',
      city: 'Phnom Penh',
      country: 'Cambodia',
      isDefault: true,
    ),
  ],
);

/// Pushes [screen] on top of a page showing HOST.
Future<void> _open(
  WidgetTester tester,
  FakeAppHarness harness,
  Widget screen,
) async {
  await tester.pumpWidget(
    AppScope(
      dependencies: harness.dependencies,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => screen),
              ),
              child: const Text('HOST'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('HOST'));
  await tester.pumpAndSettle();
}

Future<FakeAppHarness> _openKhqr(
  WidgetTester tester, {
  void Function(FakeAppHarness harness)? configure,
}) async {
  final harness = _harness();
  configure?.call(harness);
  await harness.dependencies.storefrontController.bootstrap();
  await _open(
    tester,
    harness,
    KhqrPaymentScreen(order: _order.toCheckoutOrder()),
  );
  return harness;
}

Future<void> _tapButton(WidgetTester tester, String text) async {
  final button = find.widgetWithText(AppButton, text);
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
}

/// Confirms the cancel dialog and stops while the request is still in flight.
Future<void> _startCancel(WidgetTester tester) async {
  await _tapButton(tester, 'Cancel order');
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cancel order').last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _expectOnHost() {
  expect(find.text('HOST'), findsOneWidget);
  expect(find.byType(KhqrPaymentScreen, skipOffstage: false), findsNothing);
}

void main() {
  testWidgets('back asks before leaving an active payment', (tester) async {
    await _openKhqr(tester);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(find.text('Leave payment?'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(
          r'^Order MA-20261221-001 is reserved until \d{1,2}:\d{2} [AP]M\. '
          r'Pay before then from Profile > Order History, '
          r'or it will be cancelled automatically\.$',
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Leave payment?'), findsNothing);
    expect(find.byType(KhqrPaymentScreen), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    _expectOnHost();
  });

  testWidgets('system back asks before leaving an active payment', (
    tester,
  ) async {
    await _openKhqr(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave payment?'), findsOneWidget);

    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    _expectOnHost();
  });

  testWidgets('PAY LATER leaves without a dialog and keeps the order', (
    tester,
  ) async {
    final harness = await _openKhqr(tester);

    await _tapButton(tester, 'Pay later & return to store');
    await tester.pumpAndSettle();

    _expectOnHost();
    expect(
      harness.orderRepo.orders['ord-1']!.status,
      OrderStatus.paymentPending,
    );
  });

  testWidgets('CANCEL ORDER confirms, cancels and returns to the store', (
    tester,
  ) async {
    final harness = await _openKhqr(tester);

    await _tapButton(tester, 'Cancel order');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('If you have already paid, keep the order'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel order').last);
    await tester.pumpAndSettle();

    _expectOnHost();
    expect(harness.orderRepo.orders['ord-1']!.status, OrderStatus.cancelled);
    expect(find.text('Order cancelled.'), findsOneWidget);
  });

  testWidgets('a failed cancel stays on the QR and keeps polling', (
    tester,
  ) async {
    await _openKhqr(tester, configure: (h) => h.orderRepo.failCancel = true);

    await _tapButton(tester, 'Cancel order');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel order').last);
    await tester.pumpAndSettle();
    expect(find.byType(KhqrCardWidget), findsOneWidget);
    expect(find.textContaining('while payment is pending'), findsOneWidget);

    // Small steps reach success before the snackbar would time out by itself.
    final success = find.byType(PaymentSuccessScreen);
    for (var i = 0; i < 40 && success.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(success, findsOneWidget);
    expect(find.textContaining('while payment is pending'), findsNothing);
  });

  testWidgets('payment confirmed behind the exit dialog lands on success', (
    tester,
  ) async {
    await _openKhqr(tester);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(find.text('Leave payment?'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
    expect(find.text('Leave payment?'), findsNothing);
    // The QR must not survive underneath the success screen.
    expect(find.byType(KhqrPaymentScreen, skipOffstage: false), findsNothing);

    await _tapButton(tester, 'Continue shopping');
    await tester.pumpAndSettle();
    _expectOnHost();
  });

  testWidgets('payment confirmed behind the cancel dialog keeps the order', (
    tester,
  ) async {
    final harness = await _openKhqr(tester);

    await _tapButton(tester, 'Cancel order');
    await tester.pumpAndSettle();
    expect(find.byType(CancelOrderDialog), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
    expect(find.byType(CancelOrderDialog), findsNothing);
    expect(find.byType(KhqrPaymentScreen, skipOffstage: false), findsNothing);
    expect(harness.orderRepo.orders['ord-1']!.status, OrderStatus.paid);
  });

  // The refusal arrives while success is still sliding in, or long after.
  for (final delay in const [
    Duration(milliseconds: 100),
    Duration(seconds: 1),
  ]) {
    testWidgets('payment confirmed during a cancel wins (refused after '
        '${delay.inMilliseconds} ms)', (tester) async {
      final gate = Completer<void>();
      await _openKhqr(
        tester,
        configure: (h) => h.orderRepo
          ..cancelGate = gate
          ..failCancel = true,
      );
      await _startCancel(tester);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      await tester.pump();
      await tester.pump(delay);
      expect(find.byType(PaymentSuccessScreen), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PaymentSuccessScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
    });
  }

  final exits = <String, Future<void> Function(WidgetTester)>{
    'AppBar back': (tester) =>
        tester.tap(find.byIcon(Icons.arrow_back_ios_new)),
    'system back': (tester) => tester.binding.handlePopRoute(),
    'Pay later': (tester) => _tapButton(tester, 'Pay later & return to store'),
  };
  for (final MapEntry(key: name, value: leave) in exits.entries) {
    for (final failCancel in [false, true]) {
      // The answer arrives while the screen slides out, or after it is gone.
      for (final midSlide in [true, false]) {
        testWidgets('$name leaves during a cancel that later '
            '${failCancel ? 'fails' : 'succeeds'} '
            '(${midSlide ? 'mid-slide' : 'after leaving'})', (tester) async {
          final gate = Completer<void>();
          final harness = await _openKhqr(
            tester,
            configure: (h) => h.orderRepo
              ..cancelGate = gate
              ..failCancel = failCancel,
          );
          await _startCancel(tester);

          await leave(tester);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
          expect(find.text('Leave payment?'), findsNothing);
          if (!midSlide) {
            await tester.pumpAndSettle();
            _expectOnHost();
          }

          gate.complete();
          await tester.pumpAndSettle();
          _expectOnHost();
          expect(find.byType(SnackBar), findsNothing);
          expect(tester.takeException(), isNull);
          expect(
            harness.orderRepo.orders['ord-1']!.status,
            failCancel ? OrderStatus.paymentPending : OrderStatus.cancelled,
          );
        });
      }
    }
  }

  testWidgets('payment confirmed while the screen slides out stays on HOST', (
    tester,
  ) async {
    final gate = Completer<void>();
    await _openKhqr(tester, configure: (h) => h.paymentRepo.verifyGate = gate);
    await tester.pump(const Duration(milliseconds: 3500));
    expect(gate.isCompleted, isFalse);

    await _tapButton(tester, 'Pay later & return to store');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(KhqrPaymentScreen), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();

    _expectOnHost();
    expect(find.byType(PaymentSuccessScreen), findsNothing);
  });

  testWidgets('double tapping CANCEL ORDER opens one dialog', (tester) async {
    await _openKhqr(tester);

    await _tapButton(tester, 'Cancel order');
    await tester.tap(
      find.widgetWithText(AppButton, 'Cancel order'),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(CancelOrderDialog), findsOneWidget);

    await tester.tap(find.text('Keep order'));
    await tester.pumpAndSettle();
    expect(find.byType(CancelOrderDialog), findsNothing);
    expect(find.byType(KhqrCardWidget), findsOneWidget);
  });

  testWidgets('expired payment explains the outcome and leaves freely', (
    tester,
  ) async {
    await _openKhqr(
      tester,
      configure: (h) => h.paymentRepo.startExpired = true,
    );

    expect(find.text('Payment expired'), findsOneWidget);
    expect(find.textContaining('concierge@ma-atelier.test'), findsOneWidget);
    expect(find.text('Regenerate QR'), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
    await tester.pumpAndSettle();
    expect(find.text('Leave payment?'), findsNothing);
    _expectOnHost();
  });

  testWidgets('CHECK STATUS on an expired payment shows why it failed', (
    tester,
  ) async {
    await _openKhqr(
      tester,
      configure: (h) => h.paymentRepo
        ..startExpired = true
        ..verifyError = const ApiException(
          statusCode: 503,
          errorCode: 'DOWN',
          message: 'Bakong is not answering.',
        ),
    );

    await _tapButton(tester, 'Check status');
    await tester.pumpAndSettle();
    expect(find.text('Bakong is not answering.'), findsOneWidget);
    expect(find.text('Payment expired'), findsOneWidget);
  });

  testWidgets('coming back to an expired payment checks it again', (
    tester,
  ) async {
    await _openKhqr(
      tester,
      configure: (h) => h.paymentRepo.startExpired = true,
    );
    expect(find.text('Payment expired'), findsOneWidget);

    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.byType(PaymentSuccessScreen), findsOneWidget);
  });

  testWidgets('a missing Bakong app is explained', (tester) async {
    final harness = _harness();
    await _open(
      tester,
      harness,
      KhqrPaymentScreen(
        order: _order.toCheckoutOrder(),
        onLaunchDeepLink: (_) async =>
            throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
      ),
    );

    await _tapButton(tester, 'Open in Bakong');
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Unable to open Bakong app on this device.'),
      findsOneWidget,
    );
  });

  final screens = <String, (Widget, String)>{
    'KHQR': (
      KhqrPaymentScreen(order: _order.toCheckoutOrder()),
      'Cancel order',
    ),
    'Checkout': (const CheckoutScreen(), 'Place order · \$120.00'),
    'PaymentSuccess': (
      PaymentSuccessScreen(
        order: _order.toCheckoutOrder(),
        payment: const KhqrPayment(
          paymentId: 'pay-1',
          orderId: 'ord-1',
          orderNumber: 'MA-20261221-001',
          orderStatus: 'PAID',
          paymentStatus: PaymentStatus.paid,
          amount: 108.0,
          qrPayload: '',
        ),
      ),
      'Continue shopping',
    ),
    'OrderDetail': (
      const OrderDetailScreen(orderId: 'ord-1'),
      'Continue shopping',
    ),
  };
  for (final MapEntry(key: name, value: (screen, lastButton))
      in screens.entries) {
    testWidgets('last button clears a 34 px bottom inset on $name', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      // Large text makes even the short success screen scroll.
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final harness = _harness();
      await harness.dependencies.addressController.loadAddresses(refresh: true);
      await harness.dependencies.cartController.loadCart(refresh: true);
      await _open(tester, harness, screen);

      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -2000),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.widgetWithText(AppButton, lastButton)).bottom,
        lessThanOrEqualTo(844 - 34),
      );
    });
  }
}
