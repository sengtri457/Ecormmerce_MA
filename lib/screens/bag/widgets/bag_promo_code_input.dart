import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../widgets/min_tap_area.dart';

class BagPromoCodeInput extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onApply;
  final bool isLoading;
  final String? appliedCode;
  final String? feedbackMessage;
  final bool isError;
  final VoidCallback? onClear;

  const BagPromoCodeInput({
    super.key,
    required this.controller,
    required this.onApply,
    this.isLoading = false,
    this.appliedCode,
    this.feedbackMessage,
    this.isError = false,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasApplied = appliedCode != null && appliedCode!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(
              color: isError ? AppColors.saleRed : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: TextField(
                    controller: controller,
                    // Clear of the floating checkout bar when the keyboard opens.
                    scrollPadding: EdgeInsets.fromLTRB(
                      20,
                      20,
                      20,
                      MediaQuery.paddingOf(context).bottom + 20,
                    ),
                    textCapitalization: TextCapitalization.characters,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'PROMO CODE',
                      hintStyle: AppTypography.formLabel.copyWith(
                        color: AppColors.placeholder,
                        fontSize: 12,
                        letterSpacing: 1.0,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              InkWell(
                onTap: isLoading ? null : onApply,
                child: Container(
                  height: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  decoration: const BoxDecoration(
                    color: AppColors.black,
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(AppRadius.sm),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : Text(
                          'APPLY',
                          style: AppTypography.badge.copyWith(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            fontSize: 11,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        if (hasApplied) ...[
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: EdgeInsets.only(left: 10, right: onClear == null ? 10 : 0),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_offer_outlined,
                  size: 13,
                  color: AppColors.textPrimary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    appliedCode!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.badge.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (onClear != null) ...[
                  InkWell(
                    onTap: onClear,
                    child: MinTapArea(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'REMOVE',
                          style: AppTypography.badge.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.saleRed,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (feedbackMessage != null && feedbackMessage!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            feedbackMessage!,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 12,
              color: isError ? AppColors.saleRed : AppColors.success,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}
