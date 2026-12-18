import 'package:ecormmerce_ma/models/cart_item.dart';
import 'package:ecormmerce_ma/models/promotion_validation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Cart & Promotion DTOs', () {
    test('CartModel.fromJson parses CartResponse and CartItemResponse fields', () {
      final cart = CartModel.fromJson({
        'items': [
          {
            'id': 'cart-item-uuid-1',
            'variantId': 'variant-uuid-1',
            'productId': 101,
            'productUuid': 'product-uuid-101',
            'sku': 'COAT-BLK-M',
            'title': 'Atelier Wool Coat',
            'brand': 'MA Atelier',
            'colorName': 'Black',
            'colorHex': '#000000',
            'size': 'M',
            'imageUrl': 'https://cdn.example.com/coat.jpg',
            'displayUnitPrice': 80.0,
            'originalPrice': 100.0,
            'lineTotal': 80.0,
            'quantity': 1,
            'availableStock': 4,
            'available': true,
            'selected': true,
            'createdAt': '2026-12-18T00:00:00Z',
            'updatedAt': '2026-12-18T01:00:00Z',
          },
        ],
        'totalLineItems': 1,
        'totalQuantity': 1,
        'selectedQuantity': 1,
        'estimatedSubtotal': 80.0,
        'estimatedShippingFee': 2.5,
        'freeShippingThreshold': 100.0,
        'estimatedTotal': 82.5,
        'currency': 'USD',
        'pricingNote':
            'Display prices only; authoritative prices and inventory availability are recalculated at checkout.',
      });

      expect(cart.items, hasLength(1));
      final item = cart.items.single;
      expect(item.id, 'cart-item-uuid-1');
      expect(item.variantId, 'variant-uuid-1');
      expect(item.productId, 101);
      expect(item.sku, 'COAT-BLK-M');
      expect(item.colorName, 'Black');
      expect(item.colorHex, '#000000');
      expect(item.displayUnitPrice, 80.0);
      expect(item.originalPrice, 100.0);
      expect(item.lineTotal, 80.0);
      expect(item.availableStock, 4);
      expect(item.available, isTrue);
      expect(item.selected, isTrue);

      expect(cart.estimatedSubtotal, 80.0);
      expect(cart.estimatedShippingFee, 2.5);
      expect(cart.freeShippingThreshold, 100.0);
      expect(cart.estimatedTotal, 82.5);
      expect(cart.currency, 'USD');
      expect(cart.pricingNote, contains('authoritative prices'));
    });

    test('PromotionValidation.fromJson parses valid and invalid responses', () {
      final valid = PromotionValidation.fromJson({
        'promotionId': 'promo-uuid-1',
        'code': 'VIP10',
        'valid': true,
        'discountType': 'PERCENTAGE',
        'discountValue': 10.0,
        'evaluatedSubtotal': 120.0,
        'discountAmount': 12.0,
        'message': '10% VIP discount applied',
      });

      expect(valid.promotionId, 'promo-uuid-1');
      expect(valid.code, 'VIP10');
      expect(valid.valid, isTrue);
      expect(valid.discountType, 'PERCENTAGE');
      expect(valid.evaluatedSubtotal, 120.0);
      expect(valid.discountAmount, 12.0);
      expect(valid.message, '10% VIP discount applied');

      final invalid = PromotionValidation.fromJson({
        'code': 'EXPIRED',
        'valid': false,
        'message': 'Promotion has expired.',
      });

      expect(invalid.valid, isFalse);
      expect(invalid.discountAmount, 0.0);
      expect(invalid.message, 'Promotion has expired.');
    });
  });
}
