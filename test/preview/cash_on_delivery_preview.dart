// The cash on delivery screens with fake data, no backend needed:
//   flutter run -d chrome -t test/preview/cash_on_delivery_preview.dart
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/helpers/app_colors.dart';
import 'package:ecormmerce_ma/helpers/app_typography.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/payment/cash_order_placed_screen.dart';
import 'package:flutter/material.dart';

import '../helpers/fake_app_dependencies.dart';

const _khqr = PaymentMethodOption(method: PaymentMethod.bakongKhqr);
const _khqrOff = PaymentMethodOption(
  method: PaymentMethod.bakongKhqr,
  enabled: false,
  unavailableReason: 'Bakong is temporarily unavailable.',
);
const _cash = PaymentMethodOption(
  method: PaymentMethod.cashOnDelivery,
  isDefault: true,
);

final _scenes = <(String, List<PaymentMethodOption>, Widget)>[
  ('Checkout: both methods', const [_cash, _khqr], const CheckoutScreen()),
  (
    'Checkout: KHQR unavailable',
    const [_cash, _khqrOff],
    const CheckoutScreen(),
  ),
  ('Checkout: today\'s backend, KHQR only', const [], const CheckoutScreen()),
  (
    'Order details: cash still to pay',
    const [],
    const OrderDetailScreen(orderId: 'cod-1'),
  ),
  (
    'Order details: cash order delivered',
    const [],
    const OrderDetailScreen(orderId: 'cod-2'),
  ),
  ('Order history', const [], const OrderHistoryScreen()),
  (
    'Order placed',
    const [],
    CashOrderPlacedScreen(
      order: _order(
        'cod-1',
        'MA-20261226-001',
        OrderStatus.processing,
      ).toCheckoutOrder(),
    ),
  ),
  (
    'Order details: cash order on its way',
    const [],
    const OrderDetailScreen(orderId: 'cod-3'),
  ),
  (
    'Order details: KHQR not paid yet',
    const [],
    const OrderDetailScreen(orderId: 'qr-1'),
  ),
];

const _items = [
  CheckoutItemSnapshot(
    variantId: 'var-1',
    productId: 101,
    sku: 'SKU-1',
    title: 'Structured Wool Blazer',
    brand: 'MA Atelier',
    colorName: 'Black',
    size: 'M',
    imageUrl: 'assets/images/products/image1.jpg',
    unitPrice: 62,
    quantity: 1,
    lineTotal: 62,
  ),
  CheckoutItemSnapshot(
    variantId: 'var-2',
    productId: 102,
    sku: 'SKU-2',
    title: 'Relaxed Cotton Shirt',
    brand: 'MA Atelier',
    colorName: 'White',
    size: 'L',
    imageUrl: 'assets/images/products/image2.jpg',
    unitPrice: 10,
    quantity: 2,
    lineTotal: 20,
  ),
];

OrderDetail _order(
  String id,
  String number,
  OrderStatus status, {
  PaymentMethod method = PaymentMethod.cashOnDelivery,
}) => OrderDetail(
  orderId: id,
  orderNumber: number,
  status: status,
  paymentMethod: method.apiValue,
  items: _items,
  shippingAddress: const ShippingAddressSnapshot(
    recipientName: 'Sokha Vannak',
    recipientPhone: '+855 12 345 678',
    street: 'No. 42, Preah Norodom Blvd',
    city: 'Phnom Penh',
    country: 'Cambodia',
  ),
  statusHistory: [
    OrderStatusHistoryEntry(
      id: 'h2',
      toStatus: status.apiValue,
      changedAt: DateTime(2026, 12, 27, 9, 30),
    ),
    OrderStatusHistoryEntry(
      id: 'h1',
      toStatus: 'PROCESSING',
      note: 'Order placed (Cash on Delivery); awaiting fulfillment',
      changedAt: DateTime(2026, 12, 26, 14, 5),
    ),
  ],
  deliveredAt: status == OrderStatus.delivered ? DateTime(2026, 12, 27) : null,
  paymentTransactionId: method == PaymentMethod.cashOnDelivery
      ? 'COD-$number'
      : null,
  exchangeRate: 4100,
  subtotal: 82,
  shippingFee: 2.5,
  discountAmount: 0,
  totalAmount: 84.5,
  estimatedShipDate: '2026-12-29',
  createdAt: DateTime(2026, 12, 26),
);

FakeAppHarness _newHarness(List<PaymentMethodOption> methods) {
  final harness = buildFakeAppHarness(
    signedIn: true,
    initialCartItems: [
      CartItem(
        id: 'ci-1',
        productId: 101,
        variantId: 'var-1',
        title: 'STRUCTURED WOOL BLAZER',
        brand: 'MA Atelier',
        price: 82,
        originalPrice: 82,
        color: 'Black',
        size: 'M',
        quantity: 1,
        availableStock: 3,
        available: true,
        imageUrl: 'assets/images/products/image1.jpg',
      ),
    ],
    initialAddresses: [
      UserAddress(
        id: 'addr-1',
        label: 'Home',
        recipientName: 'Sokha Vannak',
        phone: '+855 12 345 678',
        street: 'No. 42, Preah Norodom Blvd',
        city: 'Phnom Penh',
        country: 'Cambodia',
        isDefault: true,
      ),
    ],
    initialOrders: [
      _order('cod-1', 'MA-20261226-001', OrderStatus.processing),
      _order('cod-2', 'MA-20261220-007', OrderStatus.delivered),
      _order('cod-3', 'MA-20261224-003', OrderStatus.outForDelivery),
      _order(
        'qr-1',
        'MA-20261227-002',
        OrderStatus.paymentPending,
        method: PaymentMethod.bakongKhqr,
      ),
      _order('cod-4', 'MA-20261218-004', OrderStatus.cancelled),
    ],
  );
  harness.checkoutRepo.paymentMethods = methods;
  return harness;
}

void main() {
  runApp(const _Preview());
}

/// ?w=760 shows the screens at another width.
final _width = double.tryParse(Uri.base.queryParameters['w'] ?? '') ?? 390;

class _Preview extends StatefulWidget {
  const _Preview();

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  final _navigator = GlobalKey<NavigatorState>();
  var _harness = _newHarness(const []);

  @override
  void initState() {
    super.initState();
    // ?scene=1 opens the first scene directly.
    final scene = int.tryParse(Uri.base.queryParameters['scene'] ?? '');
    if (scene != null && scene > 0 && scene <= _scenes.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(scene - 1));
    }
  }

  Future<void> _open(int index) async {
    final (_, methods, screen) = _scenes[index];
    final harness = _newHarness(methods);
    final deps = harness.dependencies;
    await deps.authController.restoreSession();
    await deps.storefrontController.bootstrap();
    await deps.cartController.loadCart(refresh: true);
    await deps.addressController.loadAddresses(refresh: true);
    if (!mounted) return;
    setState(() => _harness = harness);
    await WidgetsBinding.instance.endOfFrame;
    _navigator.currentState!.push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: _harness.dependencies,
      child: MaterialApp(
        navigatorKey: _navigator,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: AppTypography.fontFamily,
          appBarTheme: const AppBarTheme(scrolledUnderElevation: 0),
          scaffoldBackgroundColor: AppColors.background,
          colorScheme: const ColorScheme.light(
            primary: AppColors.black,
            surface: AppColors.white,
          ),
        ),
        builder: (context, child) => ColoredBox(
          color: AppColors.borderDark,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: _width, maxHeight: 844),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: Size(
                    MediaQuery.sizeOf(context).width.clamp(0, _width),
                    MediaQuery.sizeOf(context).height.clamp(0, 844),
                  ),
                ),
                child: ClipRect(child: child),
              ),
            ),
          ),
        ),
        home: Scaffold(
          appBar: AppBar(title: const Text('Cash on delivery, fake data')),
          body: ListView(
            children: [
              for (final (index, scene) in _scenes.indexed)
                ListTile(
                  title: Text(scene.$1),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(index),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
