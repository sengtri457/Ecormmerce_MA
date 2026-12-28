import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/review_models.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_rating_stars.dart';

class ProductReviewsSection extends StatelessWidget {
  final ProductRatingSummary? summary;
  final List<ProductReview> reviews;
  final CustomerProductReviewStatus? myReviewStatus;
  final bool isLoggedIn;
  final bool isLoading;
  final bool hasNext;
  final VoidCallback onWriteOrEditReview;
  final VoidCallback onSignInToReview;
  final VoidCallback? onLoadMore;

  /// Set when the reviews could not be loaded.
  final VoidCallback? onRetry;

  const ProductReviewsSection({
    super.key,
    required this.summary,
    required this.reviews,
    required this.myReviewStatus,
    required this.isLoggedIn,
    required this.isLoading,
    required this.hasNext,
    required this.onWriteOrEditReview,
    required this.onSignInToReview,
    this.onLoadMore,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'CLIENT REVIEWS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.headingSmall.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              if (summary != null) ...[
                const SizedBox(width: 8),
                AppRatingStars.compact(
                  rating: summary!.averageRating,
                  reviewCount: summary!.reviewCount,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (summary != null && summary!.reviewCount > 0) ...[
            _buildDistributionBars(summary!),
            const SizedBox(height: AppSpacing.md),
          ],
          _buildEligibilityBanner(),
          const SizedBox(height: AppSpacing.md),
          if (isLoading && reviews.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.black,
                ),
              ),
            )
          else if (reviews.isEmpty && onRetry != null) ...[
            Text(
              'Unable to load reviews.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton.outlined(text: 'RETRY', height: 44, onPressed: onRetry),
          ] else if (reviews.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                'No client reviews yet. Be the first verified client to share your thoughts.',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else ...[
            ...reviews.map((review) => _buildReviewCard(context, review)),
            if (hasNext && onLoadMore != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: AppButton.outlined(
                  text: 'LOAD MORE REVIEWS',
                  height: 40,
                  onPressed: onLoadMore,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildEligibilityBanner() {
    if (!isLoggedIn) {
      return AppButton.outlined(
        text: 'SIGN IN TO WRITE A REVIEW',
        height: 42,
        onPressed: onSignInToReview,
      );
    }

    final status = myReviewStatus;
    if (status == null) {
      return const SizedBox.shrink();
    }

    if (status.hasReviewed) {
      return AppButton.outlined(
        text: 'EDIT MY REVIEW',
        height: 42,
        onPressed: onWriteOrEditReview,
      );
    }

    if (status.eligibleToReview) {
      return AppButton.outlined(
        text: 'WRITE A REVIEW',
        height: 42,
        onPressed: onWriteOrEditReview,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        'Verified purchasers with a paid or delivered order can leave a review.',
        style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
      ),
    );
  }

  Widget _buildDistributionBars(ProductRatingSummary summary) {
    final total = summary.reviewCount > 0 ? summary.reviewCount : 1;
    return Column(
      children: [5, 4, 3, 2, 1].map((star) {
        final count = summary.ratingDistribution[star] ?? 0;
        final fraction = (count / total).clamp(0.0, 1.0);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '$star★',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    backgroundColor: AppColors.surfaceSubtle,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.black,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 24,
                child: Text(
                  '$count',
                  textAlign: TextAlign.end,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildReviewCard(BuildContext context, ProductReview review) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        review.reviewerName,
                        style: AppTypography.headingSmall.copyWith(
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (review.verifiedPurchase) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(AppRadius.micro),
                        ),
                        child: Text(
                          'Verified',
                          style: AppTypography.badge.copyWith(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              AppRatingStars.compact(rating: review.rating),
            ],
          ),
          if (review.createdAt != null) ...[
            const SizedBox(height: 2),
            Text(
              MaterialLocalizations.of(
                context,
              ).formatShortDate(review.createdAt!.toLocal()),
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
          if (review.title != null && review.title!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              review.title!,
              style: AppTypography.headingSmall.copyWith(fontSize: 13),
            ),
          ],
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              review.comment!,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
