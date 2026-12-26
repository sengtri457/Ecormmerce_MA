import 'package:ecormmerce_ma/models/payment_method.dart';
import 'package:flutter_test/flutter_test.dart';

const _cash = PaymentMethodOption(
  method: PaymentMethod.cashOnDelivery,
  isDefault: true,
);
const _khqr = PaymentMethodOption(method: PaymentMethod.bakongKhqr);
const _khqrOff = PaymentMethodOption(
  method: PaymentMethod.bakongKhqr,
  enabled: false,
  unavailableReason: 'Down',
);

void main() {
  test('parses options, both boolean spellings, and skips unknown methods', () {
    final options = PaymentMethodOption.listFromJson([
      {'method': 'CASH_ON_DELIVERY', 'enabled': true, 'default': true},
      {
        'method': 'BAKONG_KHQR',
        'enabled': false,
        'isDefault': false,
        'unavailableReason': 'Down',
      },
      {'method': 'CREDIT_CARD', 'enabled': true},
    ]);
    expect(options.map((o) => o.method), [
      PaymentMethod.cashOnDelivery,
      PaymentMethod.bakongKhqr,
    ]);
    expect(options.first.isDefault, isTrue);
    expect(options.last.enabled, isFalse);
    expect(options.last.unavailableReason, 'Down');
    expect(PaymentMethodOption.listFromJson(null), isEmpty);
  });

  test('selects the default, or the first enabled method', () {
    expect(
      resolvePaymentMethod(const [_khqr, _cash], null),
      PaymentMethod.cashOnDelivery,
    );
    expect(resolvePaymentMethod(const [_khqr], null), PaymentMethod.bakongKhqr);
    expect(resolvePaymentMethod(const [_khqrOff], null), isNull);
  });

  test('keeps a choice and never replaces one that was lost', () {
    expect(
      resolvePaymentMethod(const [_khqr, _cash], PaymentMethod.bakongKhqr),
      PaymentMethod.bakongKhqr,
    );
    expect(
      resolvePaymentMethod(const [_khqrOff, _cash], PaymentMethod.bakongKhqr),
      isNull,
    );
  });

  test('an older backend without a method list means KHQR', () {
    expect(resolvePaymentMethod(const [], null), PaymentMethod.bakongKhqr);
  });
}
