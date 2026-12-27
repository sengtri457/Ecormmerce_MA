import 'package:flutter/material.dart';
import '../../../core/network/api_envelope.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/product.dart';
import '../../../models/review_models.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_image.dart';
import '../../../widgets/app_rating_stars.dart';

typedef ReviewSubmitCallback =
    Future<void> Function(double rating, String? title, String? comment);

class RateProductBottomSheet extends StatefulWidget {
  final Product product;
  final ProductReview? existingReview;
  final ReviewSubmitCallback? onSubmitReview;
  final Future<void> Function()? onDeleteReview;

  const RateProductBottomSheet({
    super.key,
    required this.product,
    this.existingReview,
    this.onSubmitReview,
    this.onDeleteReview,
  });

  static Future<bool?> show(
    BuildContext context, {
    required Product product,
    ProductReview? existingReview,
    ReviewSubmitCallback? onSubmitReview,
    Future<void> Function()? onDeleteReview,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RateProductBottomSheet(
        product: product,
        existingReview: existingReview,
        onSubmitReview: onSubmitReview,
        onDeleteReview: onDeleteReview,
      ),
    );
  }

  @override
  State<RateProductBottomSheet> createState() => _RateProductBottomSheetState();
}

class _RateProductBottomSheetState extends State<RateProductBottomSheet> {
  late double _currentRating;
  late final TextEditingController _titleController;
  late final TextEditingController _commentController;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _currentRating =
        widget.existingReview?.rating ?? widget.product.userRating ?? 5.0;
    _titleController = TextEditingController(
      text: widget.existingReview?.title ?? '',
    );
    _commentController = TextEditingController(
      text: widget.existingReview?.comment ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  String _getRatingFeedback(double rating) {
    switch (rating.toInt()) {
      case 1:
        return 'Needs Improvement';
      case 2:
        return 'Fair Quality';
      case 3:
        return 'Good Experience';
      case 4:
        return 'Very Good';
      case 5:
      default:
        return 'Exceptional Quality';
    }
  }

  Future<void> _submitRating() async {
    if (widget.onSubmitReview == null) {
      Navigator.of(context).pop(true);
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.onSubmitReview!(
        _currentRating,
        _titleController.text.trim(),
        _commentController.text.trim(),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e is ApiException ? e.displayMessage : e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _deleteReview() async {
    if (widget.onDeleteReview == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        title: Text('DELETE REVIEW?', style: AppTypography.headingSmall),
        content: Text(
          'Your rating and comments will be removed. This cannot be undone.',
          style: AppTypography.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'CANCEL',
              style: AppTypography.badge.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.alertRed,
              elevation: 0,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'DELETE',
              style: AppTypography.badge.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.onDeleteReview!();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e is ApiException ? e.displayMessage : e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final imagePath = widget.product.images.isNotEmpty
        ? widget.product.images.first
        : '';
    final isEditing = widget.existingReview != null;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        MediaQuery.of(context).viewInsets.bottom + AppSpacing.xxl,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderDark,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: AppImage(imagePath: imagePath, fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.product.brand.toUpperCase(),
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.product.title,
                          style: AppTypography.headingSmall.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                isEditing ? 'EDIT YOUR REVIEW' : 'RATE THIS PRODUCT',
                style: AppTypography.headingMedium.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap a star to give your score',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: AppRatingStars.interactive(
                  rating: _currentRating,
                  starSize: 36.0,
                  starSpacing: 10.0,
                  onRatingChanged: (val) {
                    setState(() => _currentRating = val);
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  _getRatingFeedback(_currentRating),
                  key: ValueKey<double>(_currentRating),
                  style: AppTypography.headingSmall.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.terracotta,
                  ),
                ),
              ),
              if (widget.onSubmitReview != null) ...[
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: _titleController,
                  maxLength: 255,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.black,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Headline (optional)',
                    hintText: 'Summarize your experience',
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _commentController,
                  maxLines: 3,
                  maxLength: 2000,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.black,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Review (optional)',
                    hintText: 'Share fit, fabric, and craftsmanship notes',
                    counterText: '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.alertRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              AppButton(
                text: isEditing ? 'UPDATE REVIEW' : 'SUBMIT RATING',
                isLoading: _isSubmitting,
                onPressed: _isSubmitting ? null : _submitRating,
                width: double.infinity,
              ),
              if (isEditing && widget.onDeleteReview != null) ...[
                const SizedBox(height: AppSpacing.sm),
                TextButton(
                  onPressed: _isSubmitting ? null : _deleteReview,
                  child: Text(
                    'DELETE REVIEW',
                    style: AppTypography.badge.copyWith(
                      color: AppColors.alertRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
