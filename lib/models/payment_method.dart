enum PaymentMethod {
  bakongKhqr('BAKONG_KHQR', 'Bakong KHQR'),
  cashOnDelivery('CASH_ON_DELIVERY', 'Cash on delivery');

  final String apiValue;
  final String label;

  const PaymentMethod(this.apiValue, this.label);

  static PaymentMethod? tryParse(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final method in values) {
      if (method.apiValue == normalized) return method;
    }
    return null;
  }
}

class PaymentMethodOption {
  final PaymentMethod method;
  final bool enabled;
  final bool isDefault;
  final String? unavailableReason;

  const PaymentMethodOption({
    required this.method,
    this.enabled = true,
    this.isDefault = false,
    this.unavailableReason,
  });

  /// Skips methods this app version does not know. Empty when the backend is
  /// too old to send a list.
  static List<PaymentMethodOption> listFromJson(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw.whereType<Map>())
        if (PaymentMethod.tryParse(item['method']?.toString())
            case final method?)
          PaymentMethodOption(
            method: method,
            enabled: item['enabled'] as bool? ?? false,
            isDefault: (item['isDefault'] ?? item['default']) as bool? ?? false,
            unavailableReason: item['unavailableReason'] as String?,
          ),
    ];
  }
}

/// The method an order would be placed with, or null when the shopper has to
/// choose. A choice that is no longer available is never replaced by another
/// one, because that would change how the shopper pays without asking.
PaymentMethod? resolvePaymentMethod(
  List<PaymentMethodOption> options,
  PaymentMethod? chosen,
) {
  if (options.isEmpty) return PaymentMethod.bakongKhqr;
  final enabled = options.where((o) => o.enabled);
  if (chosen != null) {
    return enabled.any((o) => o.method == chosen) ? chosen : null;
  }
  return (enabled.where((o) => o.isDefault).firstOrNull ?? enabled.firstOrNull)
      ?.method;
}
