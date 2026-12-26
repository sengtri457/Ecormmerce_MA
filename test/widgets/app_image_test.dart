import 'package:cached_network_image/cached_network_image.dart';
import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/product.dart';
import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:ecormmerce_ma/screens/bag/widgets/bag_item_card.dart';
import 'package:ecormmerce_ma/screens/wishlist/widgets/wishlist_item_card.dart';
import 'package:ecormmerce_ma/widgets/app_image.dart';
import 'package:ecormmerce_ma/widgets/app_wireframe.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child, {bool still = false}) =>
      tester.pumpWidget(
        MaterialApp(
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: app!,
          ),
          home: Scaffold(body: child),
        ),
      );

  testWidgets('a network image is cached, fades in, and fails to neutral', (
    tester,
  ) async {
    const image = AppImage(
      imagePath: 'https://example.com/a.png',
      width: 80,
      height: 80,
    );
    CachedNetworkImage cached() =>
        tester.widget(find.byType(CachedNetworkImage));

    await pump(tester, image);
    expect(cached().fadeInDuration, const Duration(milliseconds: 200));
    expect(find.byType(AppWireframe), findsOneWidget);
    expect(tester.getSize(find.byType(AppWireframe)), const Size(80, 80));

    // Downloads always fail in tests, see flutter_test_config.dart.
    await tester.pumpAndSettle();
    expect(find.byType(AppWireframe), findsNothing);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);

    await pump(tester, image, still: true);
    expect(cached().fadeInDuration, Duration.zero);
  });

  testWidgets('bag and wishlist never show another product as fallback', (
    tester,
  ) async {
    await pump(
      tester,
      Column(
        children: [
          BagItemCard(
            item: CartItem(
              id: 'c1',
              productId: 1,
              variantId: 'v1',
              title: 'Coat',
              brand: 'MA',
              price: 10,
              originalPrice: 10,
              color: 'Black',
              size: 'M',
              quantity: 1,
              availableStock: 3,
              available: true,
              imageUrl: 'assets/images/missing.png',
            ),
          ),
          WishlistItemCard(
            item: WishlistItem.fromProduct(
              Product.fromJson(const {
                'id': 1,
                'title': 'Coat',
                'images': ['assets/images/missing.png'],
              }),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.byIcon(Icons.image_outlined), findsNWidgets(2));
  });
}
