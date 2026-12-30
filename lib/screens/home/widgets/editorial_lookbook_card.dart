import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/department_content.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_image.dart';

class EditorialLookbookCard extends StatelessWidget {
  final LookbookConfig lookbook;
  final VoidCallback onViewLookbook;

  const EditorialLookbookCard({
    super.key,
    required this.lookbook,
    required this.onViewLookbook,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      height: 340,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AppImage(imagePath: lookbook.image, fit: BoxFit.cover),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              gradient: AppColors.photoScrim,
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lookbook.tag,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  lookbook.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.displayMedium.copyWith(
                    color: AppColors.white,
                  ),
                ),
                const SizedBox(height: 12),
                AppButton(
                  text: 'View lookbook',
                  variant: AppButtonVariant.secondary,
                  height: 46,
                  onPressed: onViewLookbook,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
