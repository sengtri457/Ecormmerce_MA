import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';
import '../models/payment_method.dart';
import '../models/storefront_models.dart';
import 'app_button.dart';
import 'sheet_handle.dart';

bool _offersCash(PublicStoreSettings settings) => settings
    .availablePaymentMethods
    .any((o) => o.enabled && o.method == PaymentMethod.cashOnDelivery);

void showPrivacySheet(BuildContext context, PublicStoreSettings settings) {
  _showPolicySheet(context, 'Privacy & security', [
    (
      'Session Security',
      'Authentication tokens are managed securely through Supabase Auth and automatically refreshed.',
    ),
    (
      'Payment Privacy',
      '${_offersCash(settings) ? 'Pay with Bakong KHQR or cash on delivery.' : 'All orders are processed via Bakong KHQR.'} ${settings.storeName} does not store card numbers on file.',
    ),
    (
      'Account Data',
      'Your shipping addresses, wishlist, and order history are scoped privately to your account.',
    ),
  ]);
}

void showTermsSheet(BuildContext context, PublicStoreSettings settings) {
  _showPolicySheet(context, 'Terms of service', [
    (
      'Orders & Payment',
      _offersCash(settings)
          ? 'Pay with Bakong KHQR when you order, or in cash when it arrives. Unpaid KHQR orders are cancelled automatically when the payment window closes.'
          : 'Orders are paid with Bakong KHQR and reserved until the payment window shown at checkout closes. Unpaid orders are cancelled automatically.',
    ),
    ('Refunds', settings.refundPolicySummary),
    (
      'Contact',
      '${settings.storeName}: ${settings.supportEmail} · ${settings.supportPhone}',
    ),
  ]);
}

void _showPolicySheet(
  BuildContext context,
  String title,
  List<(String, String)> bullets,
) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: AppTypography.headingMedium),
            const SizedBox(height: 12),
            for (final (index, (heading, body)) in bullets.indexed) ...[
              if (index > 0) const SizedBox(height: 10),
              _policyBullet(heading, body),
            ],
            const SizedBox(height: 18),
            AppButton.outlined(
              text: 'CLOSE',
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _policyBullet(String title, String description) {
  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceLight,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.headingSmall.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}
