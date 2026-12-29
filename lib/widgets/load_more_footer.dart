import 'package:flutter/material.dart';
import '../helpers/app_colors.dart';
import '../helpers/app_typography.dart';
import 'app_button.dart';

/// The end of a paged list: a spinner, or why the next page did not load.
class LoadMoreFooter extends StatelessWidget {
  final String? error;
  final VoidCallback onRetry;

  const LoadMoreFooter({super.key, required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final message = error;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: message == null
          ? const Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.black,
              ),
            )
          : Column(
              children: [
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: 160,
                  child: AppButton.outlined(text: 'RETRY', onPressed: onRetry),
                ),
              ],
            ),
    );
  }
}
