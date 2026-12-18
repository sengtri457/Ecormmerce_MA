import 'package:ecormmerce_ma/models/wishlist_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Wishlist DTOs', () {
    test('WishlistItem.fromJson parses backend WishlistItemResponse and variants', () {
      final item = WishlistItem.fromJson({
        'productId': 101,
        'productUuid': 'uuid-101',
        'title': 'Atelier Cashmere Overcoat',
        'brand': 'MA Atelier',
        'basePrice': 296.0,
        'originalPrice': 370.0,
        'discountPercent': 20,
        'rating': 4.8,
        'reviewCount': 24,
        'primaryImageUrl': 'https://cdn.example.com/coat.jpg',
        'inStock': true,
        'addedAt': '2026-12-18T01:23:45Z',
        'variants': [
          {
            'id': 'var-s',
            'sku': 'COAT-BLK-S',
            'colorName': 'Black',
            'colorHex': '#000000',
            'size': 'S',
            'stockQuantity': 0,
            'priceOverride': null,
          },
          {
            'id': 'var-m',
            'sku': 'COAT-BLK-M',
            'colorName': 'Black',
            'colorHex': '#000000',
            'size': 'M',
            'stockQuantity': 3,
            'priceOverride': 310.0,
          },
          {
            'id': 'var-ivr-m',
            'sku': 'COAT-IVR-M',
            'colorName': 'Ivory',
            'colorHex': '#F5F5DC',
            'size': 'M',
            'stockQuantity': 5,
            'priceOverride': null,
          },
        ],
      });

      expect(item.productId, 101);
      expect(item.productUuid, 'uuid-101');
      expect(item.title, 'Atelier Cashmere Overcoat');
      expect(item.basePrice, 296.0);
      expect(item.originalPrice, 370.0);
      expect(item.discountPercent, 20);
      expect(item.rating, 4.8);
      expect(item.reviewCount, 24);
      expect(item.primaryImageUrl, 'https://cdn.example.com/coat.jpg');
      expect(item.inStock, isTrue);
      expect(item.addedAt, isNotNull);
      expect(item.variants, hasLength(3));
      expect(item.availableSizes, ['S', 'M']);
      expect(item.availableColors.map((c) => c.name).toList(), ['Black', 'Ivory']);

      final sVariant = item.resolveVariant(size: 'S', colorName: 'Black');
      expect(sVariant?.id, 'var-s');
      expect(sVariant?.inStock, isFalse);

      final mBlackVariant = item.resolveVariant(size: 'M', colorName: 'Black');
      expect(mBlackVariant?.id, 'var-m');
      expect(item.effectivePriceFor(mBlackVariant), 310.0);

      final product = item.toProduct();
      expect(product.uuidId, 'uuid-101');
      expect(product.variants, hasLength(3));
      expect(product.sizes, ['S', 'M']);
      expect(product.images, ['https://cdn.example.com/coat.jpg']);
    });

    test('WishlistCheckResult.fromJson parses check payload', () {
      final result = WishlistCheckResult.fromJson({
        'productId': 101,
        'inWishlist': true,
      });

      expect(result.productId, 101);
      expect(result.inWishlist, isTrue);
    });
  });
}
