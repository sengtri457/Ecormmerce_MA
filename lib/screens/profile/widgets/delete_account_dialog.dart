import 'package:flutter/material.dart';
import '../../../controllers/auth_controller.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_typography.dart';

/// Pops true once the account is deleted.
class DeleteAccountDialog extends StatefulWidget {
  final AuthController authController;

  const DeleteAccountDialog({super.key, required this.authController});

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  bool _isDeleting = false;
  String? _error;

  Future<void> _delete() async {
    setState(() {
      _isDeleting = true;
      _error = null;
    });
    final deleted = await widget.authController.deleteAccount();
    if (!mounted) return;
    if (deleted) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _isDeleting = false;
      _error = widget.authController.errorMessage ?? 'Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isDeleting,
      child: AlertDialog(
        title: Text('Delete your account?', style: AppTypography.headingMedium),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This deletes your sign-in, name, phone number, saved addresses, bag and wishlist. You cannot undo it.',
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: 12),
              Text(
                'The shop keeps your past orders with their delivery address, your refunds and your reviews. You will not be able to open them, so save the receipts you need first.',
                style: AppTypography.bodySmall,
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.alertRed,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isDeleting ? null : () => Navigator.pop(context, false),
            child: Text(
              'KEEP ACCOUNT',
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
            onPressed: _isDeleting ? null : _delete,
            child: Text(
              _isDeleting ? 'DELETING...' : 'DELETE ACCOUNT',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: _isDeleting ? AppColors.textSecondary : AppColors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
