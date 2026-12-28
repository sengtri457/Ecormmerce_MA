import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_typography.dart';
import '../../../widgets/app_text_field.dart';

/// Pops the trimmed note (may be empty), or null when the order is kept.
class CancelOrderDialog extends StatefulWidget {
  final String orderNumber;
  final bool isCashOnDelivery;

  const CancelOrderDialog({
    super.key,
    required this.orderNumber,
    this.isCashOnDelivery = false,
  });

  @override
  State<CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<CancelOrderDialog> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Cancel order', style: AppTypography.headingMedium),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.isCashOnDelivery
                  ? 'Cancel order ${widget.orderNumber}? You have not paid anything, so there is nothing to refund.'
                  : 'Cancel order ${widget.orderNumber}? Reserved stock and pending payment sessions will be released. If you have already paid, keep the order and check the payment status instead.',
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Reason (optional)',
              hint: 'Changed my mind',
              controller: _noteController,
              maxLength: 500,
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'KEEP ORDER',
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.alertRed,
            elevation: 0,
          ),
          onPressed: () => Navigator.pop(context, _noteController.text.trim()),
          child: Text(
            'CONFIRM CANCEL',
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.white,
            ),
          ),
        ),
      ],
    );
  }
}
