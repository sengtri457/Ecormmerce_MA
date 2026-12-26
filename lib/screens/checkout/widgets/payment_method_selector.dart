import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/currency_helper.dart';
import '../../../models/payment_method.dart';

class PaymentMethodSelector extends StatelessWidget {
  final List<PaymentMethodOption> options;
  final PaymentMethod? selected;
  final double total;

  /// Null while the choice is locked, for example during order placement.
  final ValueChanged<PaymentMethod>? onChanged;

  const PaymentMethodSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.total,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.border),
      ),
      child: options.isEmpty ? _buildKhqrOnly() : _buildChoices(),
    );
  }

  Widget _buildChoices() {
    return RadioGroup<PaymentMethod>(
      groupValue: selected,
      onChanged: (method) {
        if (method == null || onChanged == null) return;
        HapticFeedback.selectionClick();
        onChanged!(method);
      },
      child: Column(
        children: [
          for (final (index, option) in options.indexed) ...[
            if (index > 0) const Divider(height: 1, color: AppColors.border),
            RadioListTile<PaymentMethod>(
              value: option.method,
              enabled: option.enabled && onChanged != null,
              activeColor: AppColors.black,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: _title(
                option.method,
                option.enabled ? AppColors.textPrimary : AppColors.textMuted,
              ),
              subtitle: _description(_describe(option)),
              secondary: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  _icon(option.method),
                  size: 24,
                  color: option.enabled ? AppColors.black : AppColors.textMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// For a backend that does not send payment methods yet.
  Widget _buildKhqrOnly() {
    const method = PaymentMethod.bakongKhqr;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(_icon(method), size: 24, color: AppColors.black),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title(method, AppColors.textPrimary),
                const SizedBox(height: 2),
                _description(
                  _describe(const PaymentMethodOption(method: method)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _title(PaymentMethod method, Color color) => Text(
    method.label,
    style: AppTypography.headingSmall.copyWith(fontSize: 13, color: color),
  );

  Widget _description(String text) => Text(
    text,
    style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
  );

  String _describe(PaymentMethodOption option) {
    if (!option.enabled) {
      final reason = option.unavailableReason?.trim() ?? '';
      return reason.isEmpty ? 'Not available right now.' : reason;
    }
    return switch (option.method) {
      PaymentMethod.bakongKhqr =>
        'You get a QR code to scan after placing the order.',
      PaymentMethod.cashOnDelivery =>
        'Pay ${total.toCurrency()} in cash when your order arrives.',
    };
  }

  IconData _icon(PaymentMethod method) => switch (method) {
    PaymentMethod.bakongKhqr => Icons.qr_code_2,
    PaymentMethod.cashOnDelivery => Icons.payments_outlined,
  };
}
