class CurrencyHelper {
  CurrencyHelper._();
  static String format(num price) {
    if (price == price.toInt()) {
      return '\$${price.toInt()}';
    }
    return '\$${price.toStringAsFixed(2)}';
  }

  /// Riel for a USD amount, rounded to 100 because that is the smallest note in
  /// use. Null when it cannot be calculated or is less than one note.
  static String? formatRiel(
    num usd,
    double? exchangeRate, {
    String currency = 'USD',
  }) {
    if (currency != 'USD' || exchangeRate == null || exchangeRate <= 0) {
      return null;
    }
    final riel = (usd * exchangeRate / 100).round() * 100;
    if (riel == 0) return null;
    final grouped = riel.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => ',',
    );
    return '$grouped riel';
  }

  /// negative discount formatting helper.
  static String formatDiscount(num discount) {
    if (discount == 0) return '\$0';
    if (discount == discount.toInt()) {
      return '-\$${discount.toInt()}';
    }
    return '-\$${discount.toStringAsFixed(2)}';
  }
}

extension CurrencyExtension on num {
  String toCurrency() => CurrencyHelper.format(this);
  String toDiscountCurrency() => CurrencyHelper.formatDiscount(this);
}
