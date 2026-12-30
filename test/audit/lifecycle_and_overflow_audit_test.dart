import 'dart:async';
import 'package:ecormmerce_ma/controllers/catalog_controller.dart';
import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/category_item.dart';
import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:ecormmerce_ma/models/department_taxonomy.dart';
import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:ecormmerce_ma/models/user_profile.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/repositories/storefront_repository.dart';
import 'package:ecormmerce_ma/screens/auth/new_password_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_in_screen.dart';
import 'package:ecormmerce_ma/screens/auth/sign_up_screen.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/catalog/filter_bottom_sheet.dart';
import 'package:ecormmerce_ma/screens/catalog/product_list_screen.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:ecormmerce_ma/screens/checkout/checkout_screen.dart';
import 'package:ecormmerce_ma/screens/home/home_screen.dart';
import 'package:ecormmerce_ma/screens/home/widgets/department_tab_bar.dart';
import 'package:ecormmerce_ma/screens/main_nav_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_detail_screen.dart';
import 'package:ecormmerce_ma/screens/orders/receipt_screen.dart';
import 'package:ecormmerce_ma/screens/orders/order_history_screen.dart';
import 'package:ecormmerce_ma/screens/payment/cash_order_placed_screen.dart';
import 'package:ecormmerce_ma/screens/payment/khqr_payment_screen.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/product/size_guide_sheet.dart';
import 'package:ecormmerce_ma/screens/product/widgets/rate_product_bottom_sheet.dart';
import 'package:ecormmerce_ma/screens/profile/saved_addresses_screen.dart';
import 'package:ecormmerce_ma/screens/refunds/my_refunds_screen.dart';
import 'package:ecormmerce_ma/screens/profile/user_profile_screen.dart';
import 'package:ecormmerce_ma/screens/profile/widgets/delete_account_dialog.dart';
import 'package:ecormmerce_ma/screens/splash/splash_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/widgets/size_picker_bottom_sheet.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_app_dependencies.dart';

class _HangingStorefrontRepo implements StorefrontRepository {
  final Completer<List<StoreBanner>> bannersCompleter = Completer();

  @override
  Future<List<StoreBanner>> getBanners() => bannersCompleter.future;

  @override
  Future<PublicStoreSettings> getSettings() async =>
      const PublicStoreSettings();

  @override
  Future<List<DepartmentTaxonomy>> getDepartments() async => const [];

  @override
  Future<List<CategoryItem>> getCategoriesByDepartment(
    String departmentId, {
    String departmentSlug = '',
  }) async => const [];

  @override
  Future<HomePageProducts> getHomePageProducts({int size = 4}) async =>
      const HomePageProducts();

  @override
  Future<DepartmentProducts> getDepartmentProducts(
    String departmentId, {
    int size = 4,
  }) async => const DepartmentProducts();
}

Future<List<String>> pumpAndCollectFlutterErrors(
  WidgetTester tester,
  Widget child, {
  required AppDependencies deps,
  Size size = const Size(360, 640),
  double textScale = 1.0,
  bool settle = false,
  Duration pumpDuration = const Duration(milliseconds: 50),
}) async {
  final captured = <String>[];
  final originalOnError = FlutterError.onError;

  FlutterError.onError = (FlutterErrorDetails details) {
    captured.add(details.toString());
  };

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;

  try {
    await tester.pumpWidget(
      AppScope(
        dependencies: deps,
        child: MaterialApp(
          builder: (context, widget) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: widget!,
          ),
          home: child,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(pumpDuration);
    }
  } finally {
    FlutterError.onError = originalOnError;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  }

  return captured;
}

Product _stressProduct() => Product.fromApiJson({
  'id': 901,
  'uuidId': 'prod-stress-901',
  'title': 'Architectural Double-Faced Cashmere Overcoat',
  'brand': 'MAISON ATELIER PARIS',
  'category': 'women',
  'subcategory': {'id': 'sub-coats', 'slug': 'coats', 'name': 'Coats'},
  'basePrice': 1299.0,
  'originalPrice': 1599.0,
  'discountPercent': 19,
  'rating': 4.9,
  'reviewCount': 128,
  'isNew': true,
  'isFeatured': true,
  'description': 'Hand-finished wool-cashmere blend overcoat.',
  'images': [
    {'id': 'img-901', 'imageUrl': '', 'displayOrder': 0},
  ],
  'variants': [
    for (final color in const [
      'Midnight Navy',
      'Obsidian Black',
      'Desert Sand',
      'Forest Moss',
      'Espresso Brown',
      'Warm Ivory',
      'Burgundy Wine',
      'Slate Grey',
    ])
      {
        'id': 'var-901-${color.replaceAll(' ', '-').toLowerCase()}',
        'sku': 'ATELIER-CASHMERE-OVERCOAT-${color.toUpperCase()}-XL',
        'colorName': color,
        'colorHex': '#222222',
        'size': 'XL',
        'stockQuantity': 3,
      },
  ],
});

WishlistItem _stressWishlistItem(Product product) => WishlistItem(
  productId: product.id,
  productUuid: product.uuidId,
  title: product.title,
  brand: product.brand,
  basePrice: product.price,
  originalPrice: product.originalPrice,
  discountPercent: product.discountPercent,
  rating: product.rating,
  reviewCount: product.reviewCount,
  inStock: true,
  variants: product.variants,
);

CartItem _stressCartItem(Product product) => CartItem(
  id: 'ci-stress-1',
  productId: product.id,
  productUuid: product.uuidId,
  variantId: product.variants.first.id,
  sku: product.variants.first.sku,
  title: product.title,
  brand: product.brand,
  price: product.price,
  originalPrice: product.originalPrice,
  color: product.variants.first.colorName,
  size: product.variants.first.size,
  quantity: 1,
  availableStock: 3,
  available: true,
  imageUrl: '',
  isSelected: true,
);

OrderDetail _stressOrder() => OrderDetail(
  orderId: 'ord-stress-1',
  orderNumber: 'MA-20261223-LONG-ORDER-001',
  status: OrderStatus.outForDelivery,
  subtotal: 1299.0,
  shippingFee: 0.0,
  discountAmount: 150.0,
  totalAmount: 1149.0,
  currency: 'USD',
  estimatedShipDate: '2026-12-28',
  refundWindowDays: 14,
  refundEligibleUntil: DateTime.now().add(const Duration(days: 14)),
  createdAt: DateTime(2026, 12, 23, 14, 30),
  items: const [
    CheckoutItemSnapshot(
      variantId: 'var-901',
      productId: 901,
      sku: 'SKU-LONG-901',
      title: 'Architectural Double-Faced Cashmere Overcoat',
      brand: 'MAISON ATELIER PARIS',
      colorName: 'Midnight Navy',
      size: 'XL',
      unitPrice: 1299.0,
      quantity: 1,
      lineTotal: 1299.0,
    ),
  ],
  statusHistory: [
    OrderStatusHistoryEntry(
      id: 'h1',
      fromStatus: 'DISPATCHED',
      toStatus: 'OUT_FOR_DELIVERY',
      note: 'Courier departed central hub',
      changedAt: DateTime(2026, 12, 23, 16, 45),
    ),
  ],
);

UserAddress _stressAddress() => UserAddress(
  id: 'addr-stress-1',
  label: 'Primary Residence',
  recipientName: 'Sokha Vannak',
  phone: '+855 12 345 678',
  street: 'No. 42, Preah Norodom Blvd, Sangkat Tonle Bassac',
  city: 'Phnom Penh',
  country: 'Cambodia',
  postalCode: '12301',
  isDefault: true,
);

void main() {
  testWidgets(
    'Signed-in MainNavScreen with unloaded controllers throws no build-phase exception',
    (tester) async {
      final harness = buildFakeAppHarness(signedIn: true);
      final deps = harness.dependencies;

      final errors = await pumpAndCollectFlutterErrors(
        tester,
        const MainNavScreen(),
        deps: deps,
        size: const Size(390, 844),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(
        errors.where((e) => e.contains('called during build')),
        isEmpty,
        reason: 'Unexpected build-phase exceptions:\n${errors.join('\n')}',
      );
      expect(
        errors.where((e) => e.contains('overflowed')),
        isEmpty,
        reason: 'Unexpected overflow errors:\n${errors.join('\n')}',
      );
    },
  );

  testWidgets(
    'HomeScreen while storefront is bootstrapping has no RenderFlex overflow',
    (tester) async {
      final hangingRepo = _HangingStorefrontRepo();
      final harness = buildFakeAppHarness(signedIn: false);
      final deps = AppDependencies.createDefault(
        config: harness.dependencies.config,
        authRepository: harness.authRepo,
        userRepository: harness.userRepo,
        storefrontRepository: hangingRepo,
        catalogRepository: harness.catalogRepo,
        reviewRepository: harness.reviewRepo,
        wishlistRepository: harness.wishlistRepo,
        cartRepository: harness.cartRepo,
        promotionRepository: harness.promotionRepo,
        addressRepository: harness.addressRepo,
        checkoutRepository: harness.checkoutRepo,
        paymentRepository: harness.paymentRepo,
        orderRepository: harness.orderRepo,
        refundRepository: harness.refundRepo,
        recommendationRepository: harness.recommendationRepo,
      );

      unawaited(deps.storefrontController.bootstrap());

      final errors = await pumpAndCollectFlutterErrors(
        tester,
        const HomeScreen(),
        deps: deps,
        size: const Size(360, 640),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      hangingRepo.bannersCompleter.complete(const []);
      await tester.pump();

      expect(
        errors.where((e) => e.contains('overflowed')),
        isEmpty,
        reason: 'Unexpected overflow errors:\n${errors.join('\n')}',
      );
    },
  );

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    for (final scale in const [1.0, 1.3, 1.6]) {
      testWidgets(
        'HomeScreen has no overflow across all 5 tabs at ${size.width.toInt()}x${size.height.toInt()} @ ${scale}x',
        (tester) async {
          final harness = buildFakeAppHarness(signedIn: false);
          final deps = harness.dependencies;
          await deps.storefrontController.bootstrap();

          final errors = <String>[];
          final originalOnError = FlutterError.onError;
          FlutterError.onError = (details) =>
              errors.add(details.exceptionAsString());

          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          try {
            await tester.pumpWidget(
              AppScope(
                dependencies: deps,
                child: MaterialApp(
                  builder: (context, widget) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: widget!,
                  ),
                  home: const HomeScreen(),
                ),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 50));

            for (final tab in const [
              'Women',
              'Men',
              'Kids',
              'Accessories',
              'Home',
            ]) {
              final label = find.descendant(
                of: find.byType(DepartmentTabBar),
                matching: find.text(tab),
              );
              await tester.ensureVisible(label);
              await tester.tap(label);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 50));
            }
          } finally {
            FlutterError.onError = originalOnError;
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          }

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();

          expect(
            errors,
            isEmpty,
            reason: 'Unexpected errors:\n${errors.join('\n')}',
          );
        },
      );
    }
  }

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    for (final scale in const [1.0, 1.3, 1.6]) {
      final tag = '${size.width.toInt()}x${size.height.toInt()} @ ${scale}x';

      testWidgets('WishlistScreen stress data has no overflow ($tag)', (
        tester,
      ) async {
        final product = _stressProduct();
        final harness = buildFakeAppHarness(
          signedIn: true,
          products: [product, ...defaultFakeProducts()],
          initialWishlistItems: [_stressWishlistItem(product)],
        );
        await harness.dependencies.wishlistController.loadWishlist(
          refresh: true,
        );

        final errors = await pumpAndCollectFlutterErrors(
          tester,
          const WishlistScreen(),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(errors, isEmpty, reason: errors.join('\n'));
      });

      testWidgets('ProductDetailScreen stress data has no overflow ($tag)', (
        tester,
      ) async {
        final product = _stressProduct();
        final harness = buildFakeAppHarness(
          signedIn: true,
          products: [product, ...defaultFakeProducts()],
        );

        final errors = await pumpAndCollectFlutterErrors(
          tester,
          ProductDetailScreen(product: product),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(errors, isEmpty, reason: errors.join('\n'));
      });

      testWidgets('ShoppingBagScreen stress data has no overflow ($tag)', (
        tester,
      ) async {
        final product = _stressProduct();
        final harness = buildFakeAppHarness(
          signedIn: true,
          products: [product, ...defaultFakeProducts()],
          initialCartItems: [_stressCartItem(product)],
        );
        await harness.dependencies.cartController.loadCart(refresh: true);

        final errors = await pumpAndCollectFlutterErrors(
          tester,
          const ShoppingBagScreen(),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(errors, isEmpty, reason: errors.join('\n'));
      });

      testWidgets(
        'CategoryScreen & ProductListScreen have no overflow ($tag)',
        (tester) async {
          final product = _stressProduct();
          final harness = buildFakeAppHarness(
            signedIn: false,
            products: [product, ...defaultFakeProducts()],
          );
          await harness.dependencies.storefrontController.bootstrap();

          final catErrors = await pumpAndCollectFlutterErrors(
            tester,
            const CategoryScreen(),
            deps: harness.dependencies,
            size: size,
            textScale: scale,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(catErrors, isEmpty, reason: catErrors.join('\n'));

          final listErrors = await pumpAndCollectFlutterErrors(
            tester,
            const ProductListScreen(
              categorySlug: 'women',
              categoryTitle: 'Architectural Tailoring Collection',
            ),
            deps: harness.dependencies,
            size: size,
            textScale: scale,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(listErrors, isEmpty, reason: listErrors.join('\n'));

          final emptyErrors = await pumpAndCollectFlutterErrors(
            tester,
            const ProductListScreen(
              categoryTitle: 'Architectural Tailoring Collection',
              subcategories: [Subcategory(id: 'sub-1', name: 'Dresses')],
              subcategoryId: 'sub-1',
              initialPriceRange: RangeValues(50, 1500),
              initialSizes: ['M'],
              initialSort: CatalogSortOption.priceLowToHigh,
            ),
            deps: buildFakeAppDependencies(products: const []),
            size: size,
            textScale: scale,
          );
          expect(find.text('Reset filters'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(emptyErrors, isEmpty, reason: emptyErrors.join('\n'));
        },
      );

      testWidgets('Checkout, Orders & KHQR screens have no overflow ($tag)', (
        tester,
      ) async {
        final product = _stressProduct();
        final order = _stressOrder();
        const cashOrder = OrderDetail(
          orderId: 'ord-cod-stress',
          orderNumber: 'MA-20261226-000001',
          status: OrderStatus.outForDelivery,
          paymentMethod: 'CASH_ON_DELIVERY',
          exchangeRate: 4100,
          subtotal: 1149,
          shippingFee: 0,
          discountAmount: 0,
          totalAmount: 1149,
        );
        final harness = buildFakeAppHarness(
          signedIn: true,
          products: [product],
          initialCartItems: [_stressCartItem(product)],
          initialAddresses: [_stressAddress()],
          initialOrders: [order, cashOrder],
        );
        await harness.dependencies.addressController.loadAddresses(
          refresh: true,
        );
        await harness.dependencies.cartController.loadCart(refresh: true);

        final checkoutErrors = await pumpAndCollectFlutterErrors(
          tester,
          const CheckoutScreen(initialPromoCode: 'SUMMERFEST2026'),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(checkoutErrors, isEmpty, reason: checkoutErrors.join('\n'));

        final historyErrors = await pumpAndCollectFlutterErrors(
          tester,
          const OrderHistoryScreen(),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(historyErrors, isEmpty, reason: historyErrors.join('\n'));

        final detailErrors = await pumpAndCollectFlutterErrors(
          tester,
          OrderDetailScreen(orderId: order.orderId),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(detailErrors, isEmpty, reason: detailErrors.join('\n'));

        final receiptErrors = await pumpAndCollectFlutterErrors(
          tester,
          ReceiptScreen(order: order),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(receiptErrors, isEmpty, reason: receiptErrors.join('\n'));

        final cashDetailErrors = await pumpAndCollectFlutterErrors(
          tester,
          OrderDetailScreen(orderId: cashOrder.orderId),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(cashDetailErrors, isEmpty, reason: cashDetailErrors.join('\n'));

        final khqrErrors = await pumpAndCollectFlutterErrors(
          tester,
          KhqrPaymentScreen(order: order.toCheckoutOrder()),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(khqrErrors, isEmpty, reason: khqrErrors.join('\n'));

        final address = _stressAddress();
        final cashErrors = await pumpAndCollectFlutterErrors(
          tester,
          CashOrderPlacedScreen(
            order: CheckoutOrder(
              orderId: 'ord-cod-stress',
              orderNumber: 'MA-20261226-000001',
              status: 'PROCESSING',
              paymentMethod: 'CASH_ON_DELIVERY',
              exchangeRate: 4100,
              subtotal: 1149,
              shippingFee: 0,
              discountAmount: 0,
              totalAmount: 1149,
              estimatedShipDate: '2026-12-29',
              shippingAddress: ShippingAddressSnapshot(
                recipientName: address.recipientName,
                recipientPhone: address.phone,
                street: address.street,
                city: address.city,
                country: address.country,
              ),
            ),
          ),
          deps: harness.dependencies,
          size: size,
          textScale: scale,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(cashErrors, isEmpty, reason: cashErrors.join('\n'));
      });

      testWidgets('Auth, Profile & SavedAddresses have no overflow ($tag)', (
        tester,
      ) async {
        final harness = buildFakeAppHarness(
          signedIn: true,
          initialAddresses: [_stressAddress()],
          userProfile: UserProfile(
            id: 'user-stress',
            fullName: 'ALEXANDRIA MONTGOMERY',
            email: 'alexandria.montgomery@ma-atelier.test',
            avatarUrl: '',
            tier: 'PLATINUM MEMBER',
            ordersCount: 14,
            wishlistCount: 28,
            addressesCount: 3,
          ),
        );
        await harness.dependencies.authController.restoreSession();
        await harness.dependencies.addressController.loadAddresses(
          refresh: true,
        );
        harness.refundRepo.refundsByOrder['ord-stress'] = const RefundModel(
          refundId: 'ref-stress',
          orderId: 'ord-stress',
          orderNumber: 'MA-20261226-000001',
          status: RefundStatus.rejected,
          amount: 12149.5,
          reason: 'Too small',
          reviewNote: 'The item was worn and washed, so it cannot be returned.',
        );

        for (final screen in const [
          SignInScreen(),
          SignUpScreen(),
          NewPasswordScreen(),
          UserProfileScreen(),
          SavedAddressesScreen(),
          MyRefundsScreen(),
        ]) {
          final errors = await pumpAndCollectFlutterErrors(
            tester,
            screen,
            deps: harness.dependencies,
            size: size,
            textScale: scale,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(
            errors,
            isEmpty,
            reason: '${screen.runtimeType}:\n${errors.join('\n')}',
          );
        }

        final googleHarness = buildFakeAppHarness(
          googleSignInEnabled: true,
        );
        for (final screen in const [SignInScreen(), SignUpScreen()]) {
          final errors = await pumpAndCollectFlutterErrors(
            tester,
            screen,
            deps: googleHarness.dependencies,
            size: size,
            textScale: scale,
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          expect(
            errors,
            isEmpty,
            reason: '${screen.runtimeType} (Google):\n${errors.join('\n')}',
          );
        }
      });
    }
  }

  testWidgets(
    'Bottom sheets, GlassFloatingNavBar (99+ badges), and SplashScreen have no overflow on short 320x480 viewport',
    (tester) async {
      final product = _stressProduct();
      final harness = buildFakeAppHarness(signedIn: false, products: [product]);
      await harness.dependencies.storefrontController.bootstrap();
      harness.dependencies.recentSearchesStore.record(product.title);

      final sheets = <Widget>[
        SizePickerBottomSheet(product: product),
        const FilterBottomSheet(
          initialPrice: RangeValues(0, 600),
          availableColors: ['Black', 'Midnight Navy Pinstripe'],
        ),
        DeleteAccountDialog(
          authController: harness.dependencies.authController,
        ),
        const ProductListScreen(autofocusSearch: true),
        const SizeGuideSheet(),
        RateProductBottomSheet(
          product: product,
          onSubmitReview: (r, t, c) async {},
        ),
        Scaffold(
          bottomNavigationBar: GlassFloatingNavBar(
            currentIndex: 2,
            onTap: (_) {},
            bagBadgeCount: 120,
            wishlistBadgeCount: 150,
          ),
        ),
        const SplashScreen(),
      ];

      for (final widget in sheets) {
        final errors = await pumpAndCollectFlutterErrors(
          tester,
          Scaffold(body: widget),
          deps: harness.dependencies,
          size: const Size(320, 480),
          textScale: 1.3,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(
          errors,
          isEmpty,
          reason: '${widget.runtimeType}:\n${errors.join('\n')}',
        );
      }
    },
  );
}
