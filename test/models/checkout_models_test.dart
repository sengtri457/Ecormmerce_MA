import 'package:ecormmerce_ma/models/checkout_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Checkout DTOs', () {
    test('CheckoutPreview.fromJson parses full CheckoutPreviewResponse', () {
      final preview = CheckoutPreview.fromJson({
        'items': [
          {
            'variantId': 'var-1',
            'productId': 101,
            'sku': 'COAT-BLK-M',
            'title': 'Atelier Wool Coat',
            'brand': 'MA Atelier',
            'colorName': 'Black',
            'size': 'M',
            'imageUrl': 'https://cdn.example.com/coat.jpg',
            'unitPrice': 120.0,
            'quantity': 1,
            'lineTotal': 120.0,
          },
        ],
        'shippingAddress': {
          'shippingAddressId': 'addr-1',
          'recipientName': 'Sok Dara',
          'recipientPhone': '+85512345678',
          'street': 'Street 271',
          'city': 'Phnom Penh',
          'country': 'Cambodia',
        },
        'totalQuantity': 1,
        'subtotal': 120.0,
        'shippingFee': 0.0,
        'discountAmount': 20.0,
        'totalAmount': 100.0,
        'appliedPromoCode': 'FIRST20',
        'currency': 'USD',
        'exchangeRate': 4100.0,
        'paymentMethod': 'BAKONG_KHQR',
        'estimatedShipDate': '2026-12-22',
        'refundWindowDays': 7,
      });

      expect(preview.items, hasLength(1));
      expect(preview.items.single.variantId, 'var-1');
      expect(preview.shippingAddress?.recipientPhone, '+85512345678');
      expect(
        preview.shippingAddress?.formattedAddress,
        'Street 271, Phnom Penh, Cambodia',
      );
      expect(preview.subtotal, 120.0);
      expect(preview.shippingFee, 0.0);
      expect(preview.discountAmount, 20.0);
      expect(preview.totalAmount, 100.0);
      expect(preview.appliedPromoCode, 'FIRST20');
      expect(preview.estimatedShipDate, '2026-12-22');
      expect(preview.refundWindowDays, 7);
    });

    test('CheckoutOrder.fromJson parses full CheckoutOrderResponse', () {
      final order = CheckoutOrder.fromJson({
        'orderId': 'ord-uuid-1',
        'orderNumber': 'MA-20261219-001',
        'status': 'PENDING_PAYMENT',
        'paymentMethod': 'BAKONG_KHQR',
        'paymentExpiresAt': '2026-12-19T16:00:00Z',
        'currency': 'USD',
        'subtotal': 120.0,
        'shippingFee': 0.0,
        'discountAmount': 20.0,
        'totalAmount': 100.0,
        'appliedPromoCode': 'FIRST20',
        'notes': 'Leave at lobby',
        'estimatedShipDate': '2026-12-22',
        'refundWindowDays': 7,
        'createdAt': '2026-12-19T15:30:00Z',
      });

      expect(order.orderId, 'ord-uuid-1');
      expect(order.orderNumber, 'MA-20261219-001');
      expect(order.status, 'PENDING_PAYMENT');
      expect(order.paymentExpiresAt, isNotNull);
      expect(order.estimatedShipDate, '2026-12-22');
      expect(order.refundWindowDays, 7);
      expect(order.notes, 'Leave at lobby');
    });
  });
}
