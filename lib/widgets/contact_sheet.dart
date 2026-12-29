import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_dimensions.dart';
import '../helpers/app_typography.dart';
import '../models/storefront_models.dart';
import 'app_button.dart';
import 'sheet_handle.dart';

/// The shop's email and phone, ready to tap. With [orderNumber] the email
/// already says which order it is about.
void showContactSheet(
  BuildContext context,
  PublicStoreSettings settings, {
  String? orderNumber,
}) {
  final hasOrder = orderNumber != null && orderNumber.isNotEmpty;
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
            Text('Contact us', style: AppTypography.headingMedium),
            const SizedBox(height: 6),
            Text(
              hasOrder
                  ? 'Ask ${settings.storeName} about order $orderNumber.'
                  : 'Ask ${settings.storeName} about sizes, orders or refunds.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            _contactTile(
              context: ctx,
              icon: Icons.email_outlined,
              label: 'Email',
              value: settings.supportEmail,
              uri: Uri(
                scheme: 'mailto',
                path: settings.supportEmail,
                // queryParameters would turn the spaces into plus signs.
                query: hasOrder
                    ? 'subject=${Uri.encodeComponent('Order $orderNumber')}'
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            _contactTile(
              context: ctx,
              icon: Icons.phone_outlined,
              label: 'Phone',
              value: settings.supportPhone,
              uri: Uri(scheme: 'tel', path: settings.supportPhone),
            ),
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

Widget _contactTile({
  required BuildContext context,
  required IconData icon,
  required String label,
  required String value,
  required Uri uri,
}) {
  return InkWell(
    onTap: () => _open(context, uri),
    borderRadius: BorderRadius.circular(AppRadius.card),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.black),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: AppTypography.badge.copyWith(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy_outlined, size: 18),
            tooltip: 'Copy $label',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              _closeAndSay(context, '$label copied.', AppColors.black);
            },
          ),
        ],
      ),
    ),
  );
}

Future<void> _open(BuildContext context, Uri uri) async {
  bool launched;
  try {
    launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on PlatformException {
    // Android throws when no app can open the link.
    launched = false;
  }
  if (!launched && context.mounted) {
    _closeAndSay(
      context,
      'Unable to open contact app on this device.',
      AppColors.alertRed,
    );
  }
}

/// The sheet covers snack bars, so it closes first.
void _closeAndSay(BuildContext context, String message, Color color) {
  final messenger = ScaffoldMessenger.of(context);
  Navigator.pop(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: AppTypography.bodySmall.copyWith(color: AppColors.white),
        ),
        backgroundColor: color,
      ),
    );
}
