import 'package:ecormmerce_ma/models/order_models.dart';
import 'package:ecormmerce_ma/models/refund_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OrderStatus & OrderSummary parsing', () {
    test('parses PAYMENT_PENDING and legacy PENDING_PAYMENT identically', () {
      expect(
        OrderStatus.fromApiValue('PAYMENT_PENDING'),
        OrderStatus.paymentPending,
      );
      expect(
        OrderStatus.fromApiValue('PENDING_PAYMENT'),
        OrderStatus.paymentPending,
      );
      expect(OrderStatus.fromApiValue('delivered'), OrderStatus.delivered);
      expect(OrderStatus.fromApiValue('REFUNDED'), OrderStatus.refunded);
    });

    test('hides estimatedShipDate on CANCELLED and REFUNDED summaries', () {
      final paid = OrderSummary.fromJson({
        'orderId': 'ord-1',
        'orderNumber': 'MA-001',
        'status': 'PAID',
        'itemCount': 2,
        'totalAmount': 120.5,
        'currency': 'USD',
        'paymentMethod': 'BAKONG_KHQR',
        'estimatedShipDate': '2026-12-23',
        'createdAt': '2026-12-21T03:00:00Z',
      });
      final cancelled = paid.copyWith(status: OrderStatus.cancelled);
      final refunded = paid.copyWith(status: OrderStatus.refunded);

      expect(paid.hasVisibleEstimatedShipDate, isTrue);
      expect(cancelled.hasVisibleEstimatedShipDate, isFalse);
      expect(refunded.hasVisibleEstimatedShipDate, isFalse);
    });

    test('hides estimatedShipDate once the order has shipped', () {
      bool visible(OrderStatus status) => OrderSummary(
        orderId: 'ord-1',
        orderNumber: 'MA-001',
        status: status,
        itemCount: 1,
        totalAmount: 10,
        estimatedShipDate: '2026-12-23',
      ).hasVisibleEstimatedShipDate;

      expect(OrderStatus.values.where(visible), [
        OrderStatus.paymentPending,
        OrderStatus.paid,
        OrderStatus.processing,
        OrderStatus.readyForPickup,
      ]);
    });
  });

  group('OrderDetail eligibility & CheckoutOrder mapping', () {
    final now = DateTime.utc(2026, 12, 21, 10, 0);

    test('parses detail, history, shipping snapshot, and items', () {
      final detail = OrderDetail.fromJson({
        'orderId': 'ord-10',
        'orderNumber': 'MA-20261221-010',
        'status': 'PAID',
        'paymentMethod': 'BAKONG_KHQR',
        'currency': 'USD',
        'paymentTransactionId': 'BAKONG-TXN-99',
        'subtotal': 100.0,
        'shippingFee': 0.0,
        'discountAmount': 10.0,
        'totalAmount': 90.0,
        'estimatedShipDate': '2026-12-24',
        'refundWindowDays': 7,
        'refundEligibleUntil': '2026-12-28T10:00:00Z',
        'shippingAddress': {
          'shippingAddressId': 'addr-1',
          'recipientName': 'Sok Dara',
          'recipientPhone': '+85512345678',
          'street': '123 Norodom Blvd',
          'city': 'Phnom Penh',
          'country': 'Cambodia',
        },
        'items': [
          {
            'variantId': 'var-1',
            'productId': 5,
            'sku': 'SKU-005-M',
            'title': 'Cashmere Knit',
            'brand': 'MA Atelier',
            'colorName': 'Ivory',
            'size': 'M',
            'unitPrice': 100.0,
            'quantity': 1,
            'lineTotal': 100.0,
          },
        ],
        'statusHistory': [
          {
            'id': 'hist-1',
            'fromStatus': 'PAYMENT_PENDING',
            'toStatus': 'PAID',
            'note': 'Payment confirmed',
            'changedAt': '2026-12-21T09:05:00Z',
          },
        ],
      });

      expect(detail.status, OrderStatus.paid);
      expect(detail.shippingAddress?.recipientName, 'Sok Dara');
      expect(detail.items.length, 1);
      expect(detail.statusHistory.length, 1);
      expect(detail.hasVisibleEstimatedShipDate, isTrue);
      expect(detail.canPayNow(now: now), isFalse);
      expect(detail.canCancel, isFalse);
      expect(detail.isRefundEligible(now: now), isTrue);
      expect(detail.isRefundEligible(now: DateTime.utc(2026, 12, 29)), isFalse);

      final checkout = detail.toCheckoutOrder();
      expect(checkout.orderId, 'ord-10');
      expect(checkout.totalAmount, 90.0);
      final roundTrip = OrderDetail.fromCheckoutOrder(checkout);
      expect(roundTrip.orderNumber, 'MA-20261221-010');
      expect(roundTrip.status, OrderStatus.paid);
    });

    test('evaluates payNow and cancel rules for PAYMENT_PENDING orders', () {
      final unexpired = OrderDetail.fromJson({
        'orderId': 'ord-p1',
        'orderNumber': 'MA-P1',
        'status': 'PAYMENT_PENDING',
        'subtotal': 50.0,
        'shippingFee': 2.5,
        'discountAmount': 0.0,
        'totalAmount': 52.5,
        'paymentExpiresAt': '2026-12-21T10:15:00Z',
      });
      final expired = OrderDetail.fromJson({
        'orderId': 'ord-p2',
        'orderNumber': 'MA-P2',
        'status': 'PAYMENT_PENDING',
        'subtotal': 50.0,
        'shippingFee': 2.5,
        'discountAmount': 0.0,
        'totalAmount': 52.5,
        'paymentExpiresAt': '2026-12-21T09:59:00Z',
      });

      expect(unexpired.canPayNow(now: now), isTrue);
      expect(unexpired.canCancel, isTrue);
      expect(unexpired.isRefundEligible(now: now), isFalse);

      expect(expired.canPayNow(now: now), isFalse);
      expect(expired.canCancel, isTrue);
    });

    test('a cash order is paid, refunded and cancelled by its own rules', () {
      OrderDetail order(OrderStatus status, String method) => OrderDetail(
        orderId: 'o',
        orderNumber: 'MA-O',
        status: status,
        paymentMethod: method,
        subtotal: 50,
        shippingFee: 0,
        discountAmount: 0,
        totalAmount: 50,
      );

      const due = {
        OrderStatus.processing,
        OrderStatus.readyForPickup,
        OrderStatus.dispatched,
        OrderStatus.outForDelivery,
      };
      for (final status in OrderStatus.values) {
        if (status == OrderStatus.paymentPending) continue;
        final cash = order(status, 'CASH_ON_DELIVERY');
        expect(cash.isCashOnDelivery, isTrue);
        expect(cash.isCashDue, due.contains(status), reason: status.name);
        expect(
          cash.canCancel,
          status == OrderStatus.processing,
          reason: status.name,
        );
        expect(
          cash.isRefundEligible(),
          status == OrderStatus.delivered,
          reason: status.name,
        );
        expect(cash.canPayNow(), isFalse, reason: status.name);
      }

      final khqr = order(OrderStatus.processing, 'BAKONG_KHQR');
      expect(khqr.isCashDue, isFalse);
      expect(khqr.canCancel, isFalse);
      expect(khqr.isRefundEligible(), isTrue);
    });
  });

  group('RefundModel parsing', () {
    test('parses all refund fields and status helpers', () {
      final refund = RefundModel.fromJson({
        'refundId': 'ref-1',
        'orderId': 'ord-1',
        'orderNumber': 'MA-001',
        'status': 'COMPLETED',
        'orderStatus': 'REFUNDED',
        'paymentStatus': 'REFUNDED',
        'amount': 90.0,
        'currency': 'USD',
        'reason': 'Wrong size received',
        'customerRefundAccount': 'bakong@id',
        'reviewNote': 'Approved and settled',
        'payoutReference': 'PAYOUT-2026-01',
        'restockInventory': true,
        'completedAt': '2026-12-22T08:00:00Z',
      });

      expect(refund.status, RefundStatus.completed);
      expect(refund.status.isTerminal, isTrue);
      expect(refund.status.isActive, isFalse);
      expect(refund.orderStatus, OrderStatus.refunded);
      expect(refund.reviewNote, 'Approved and settled');
      expect(refund.payoutReference, 'PAYOUT-2026-01');
      expect(refund.restockInventory, isTrue);

      expect(RefundStatus.requested.isActive, isTrue);
      expect(RefundStatus.approved.isActive, isTrue);
      expect(RefundStatus.rejected.canResubmit, isTrue);
    });
  });
}
