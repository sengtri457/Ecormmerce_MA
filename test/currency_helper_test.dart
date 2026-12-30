import 'package:flutter_test/flutter_test.dart';
import 'package:ecormmerce_ma/helpers/currency_helper.dart';

void main() {
  group('CurrencyHelper Tests', () {
    test('formats whole numbers with cents', () {
      expect(CurrencyHelper.format(160), '\$160.00');
      expect(CurrencyHelper.format(160.0), '\$160.00');
      expect(CurrencyHelper.format(0), '\$0.00');
    });

    test('formats fractional numbers with two decimal places', () {
      expect(CurrencyHelper.format(160.50), '\$160.50');
      expect(CurrencyHelper.format(160.99), '\$160.99');
      expect(CurrencyHelper.format(15.2), '\$15.20');
    });

    test('formats discount amounts with negative sign', () {
      expect(CurrencyHelper.formatDiscount(50), '-\$50.00');
      expect(CurrencyHelper.formatDiscount(50.0), '-\$50.00');
      expect(CurrencyHelper.formatDiscount(50.25), '-\$50.25');
      expect(CurrencyHelper.formatDiscount(0), '\$0.00');
    });

    test('shows riel rounded to 100, only when it can be calculated', () {
      expect(CurrencyHelper.formatRiel(84.5, 4100), '346,500 riel');
      expect(CurrencyHelper.formatRiel(1149, 4100), '4,710,900 riel');
      expect(CurrencyHelper.formatRiel(84.5, null), isNull);
      // Below the smallest note: "0 riel" would be wrong.
      expect(CurrencyHelper.formatRiel(0.01, 4100), isNull);
      expect(CurrencyHelper.formatRiel(84.5, 0), isNull);
      expect(CurrencyHelper.formatRiel(84.5, 4100, currency: 'KHR'), isNull);
    });

    test('CurrencyExtension works seamlessly on num', () {
      expect(160.toCurrency(), '\$160.00');
      expect(289.5.toCurrency(), '\$289.50');
      expect(50.toDiscountCurrency(), '-\$50.00');
    });
  });
}
