import 'package:ecormmerce_ma/core/di/app_scope.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/screens/bag/shopping_bag_screen.dart';
import 'package:ecormmerce_ma/screens/category/category_screen.dart';
import 'package:ecormmerce_ma/screens/home/widgets/category_horizontal_list.dart';
import 'package:ecormmerce_ma/screens/home/widgets/department_category_grid.dart';
import 'package:ecormmerce_ma/screens/home/widgets/department_tab_bar.dart';
import 'package:ecormmerce_ma/screens/home/widgets/home_section_header.dart';
import 'package:ecormmerce_ma/screens/product/product_detail_screen.dart';
import 'package:ecormmerce_ma/screens/wishlist/wishlist_screen.dart';
import 'package:ecormmerce_ma/widgets/trust_badges.dart';
import 'package:ecormmerce_ma/models/storefront_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'helpers/fake_app_dependencies.dart';

void main() {
  group('Home Modular Widgets Tests', () {
    testWidgets('DepartmentTabBar renders all 5 department tabs and handles taps', (
      tester,
    ) async {
      String selected = 'women';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DepartmentTabBar(
              selectedDepartmentId: selected,
              onDepartmentSelected: (id) => selected = id,
            ),
          ),
        ),
      );

      expect(find.text('Women'), findsOneWidget);
      expect(find.text('Men'), findsOneWidget);
      expect(find.text('Kids'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Accessories'), findsOneWidget);

      await tester.tap(find.text('Men'));
      await tester.pump();
      expect(selected, 'men');
    });

    testWidgets('HomeSectionHeader renders title and triggers action tap', (
      tester,
    ) async {
      bool actionTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeSectionHeader(
              title: 'NEW IN WOMEN',
              actionText: 'SWIPE TO VIEW',
              onActionTap: () => actionTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('NEW IN WOMEN'), findsOneWidget);
      expect(find.text('SWIPE TO VIEW'), findsOneWidget);

      await tester.tap(find.text('SWIPE TO VIEW'));
      await tester.pump();
      expect(actionTapped, true);
    });

    testWidgets('CategoryHorizontalList renders pill items and triggers tap callback', (
      tester,
    ) async {
      CategoryPillItem? tappedItem;
      final items = [
        const CategoryPillItem(
          id: 'dresses',
          label: 'Dresses',
          icon: 'assets/images/products/image1.jpg',
        ),
        const CategoryPillItem(
          id: 'shoes',
          label: 'Shoes',
          icon: 'assets/images/products/image3.jpg',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CategoryHorizontalList(
              items: items,
              onItemTap: (item) => tappedItem = item,
            ),
          ),
        ),
      );

      expect(find.text('Dresses'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);

      await tester.tap(find.text('Dresses'));
      await tester.pump();
      expect(tappedItem?.id, 'dresses');
    });

    testWidgets('DepartmentCategoryGrid renders category banners and handles tap', (
      tester,
    ) async {
      CategoryBannerItem? tapped;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DepartmentCategoryGrid(
                banners: const [
                  CategoryBannerItem(
                    id: 'accessories',
                    title: 'Accessories',
                    imagePath: 'assets/images/category/banner1.jpg',
                    slug: 'accessories',
                  ),
                  CategoryBannerItem(
                    id: 'clothing',
                    title: 'CLOTHING',
                    imagePath: 'assets/images/category/banner3.jpg',
                    slug: 'clothing',
                  ),
                  CategoryBannerItem(
                    id: 'shoes',
                    title: 'Shoes',
                    imagePath: 'assets/images/category/banner2.jpg',
                    slug: 'shoes',
                  ),
                ],
                onBannerTap: (banner) => tapped = banner,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Accessories'), findsOneWidget);
      expect(find.text('CLOTHING'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);

      await tester.tap(find.text('Accessories'));
      await tester.pump();
      expect(tapped?.id, 'accessories');
    });

    testWidgets('TrustBadges renders the delivery and refund columns', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: TrustBadges(settings: PublicStoreSettings())),
        ),
      );

      expect(find.text('Delivery'), findsOneWidget);
      expect(find.text('7-day refunds'), findsOneWidget);
    });

    testWidgets('CategoryScreen renders category cards, accordions and switches grid/list', (
      tester,
    ) async {
      final deps = buildFakeAppDependencies(signedIn: true);
      await deps.storefrontController.bootstrap();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: const MaterialApp(home: Scaffold(body: CategoryScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Category'), findsOneWidget);
      expect(find.text('Women'), findsOneWidget);
      expect(find.text('Men'), findsOneWidget);
      expect(find.text('Kids'), findsOneWidget);
      expect(find.text('Clothes'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);
      expect(find.text('Accessories'), findsWidgets);
      expect(find.text('The everyday edit'), findsOneWidget);
      expect(find.text('Browse products'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.grid_view_sharp));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.crop_16_9_outlined));
      await tester.pump();

      await tester.tap(find.text('Men'));
      await tester.pumpAndSettle();
      expect(find.text('Clothes'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);
      expect(find.text('Accessories'), findsWidgets);

      await tester.tap(find.text('Kids'));
      await tester.pumpAndSettle();
      expect(find.text('Clothes'), findsOneWidget);
      expect(find.text('Shoes'), findsOneWidget);
      expect(find.text('Accessories'), findsWidgets);
    });

    testWidgets('WishlistScreen renders Wishlist header, back button, and Go to Bag actions', (
      tester,
    ) async {
      bool bagTapped = false;
      bool backTapped = false;
      final deps = buildFakeAppDependencies(signedIn: true);
      await deps.authController.restoreSession();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: WishlistScreen(
              onNavigateToBag: () => bagTapped = true,
              onBack: () => backTapped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Wishlist'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
      expect(find.byIcon(Icons.shopping_bag_outlined), findsWidgets);

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      expect(backTapped, true);

      final appbarBagIcon = find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.shopping_bag_outlined),
      );
      await tester.tap(appbarBagIcon);
      expect(bagTapped, true);
    });

    testWidgets('ShoppingBagScreen renders bag header, back button, and wishlist navigation', (
      tester,
    ) async {
      bool wishlistTapped = false;
      bool backTapped = false;
      final deps = buildFakeAppDependencies(signedIn: true);
      await deps.authController.restoreSession();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(
            home: ShoppingBagScreen(
              onNavigateToWishlist: () => wishlistTapped = true,
              onBack: () => backTapped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bag'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      expect(backTapped, true);

      await tester.tap(find.byIcon(Icons.favorite_border));
      expect(wishlistTapped, true);
    });

    testWidgets('ProductDetailScreen renders modular sections and handles Add to Bag', (
      tester,
    ) async {
      final sampleProduct = Product(
        id: 101,
        uuidId: 'prod-uuid-101',
        title: 'Structured Oversized Wool Blazer',
        brand: 'MA STUDIO',
        category: 'women',
        subcategory: 'w_coats',
        price: 289.0,
        originalPrice: 385.0,
        discountPercent: 25,
        rating: 4.9,
        reviewCount: 128,
        isNew: true,
        isFeatured: true,
        description: 'Tailored virgin wool blazer.',
        material: '100% Virgin Wool.',
        care: 'Specialist dry clean.',
        colors: [ProductColor(name: 'Noir', hex: '#1E1E1E')],
        sizes: ['S', 'M', 'L'],
        images: const [],
        variants: const [
          ProductVariant(
            id: 'var-101-s',
            sku: 'BLZ-NOIR-S',
            colorName: 'Noir',
            colorHex: '#1E1E1E',
            size: 'S',
            stockQuantity: 5,
          ),
        ],
      );
      final deps = buildFakeAppDependencies(
        signedIn: true,
        products: [sampleProduct],
      );
      await deps.authController.restoreSession();

      await tester.pumpWidget(
        AppScope(
          dependencies: deps,
          child: MaterialApp(home: ProductDetailScreen(product: sampleProduct)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('MA STUDIO'), findsWidgets);
      expect(find.textContaining('Add to bag'), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Size & fit'), findsOneWidget);

      await tester.tap(find.textContaining('Add to bag'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to bag'));
      await tester.pumpAndSettle();
      expect(deps.cartController.totalQuantity, 1);
    });
  });
}
