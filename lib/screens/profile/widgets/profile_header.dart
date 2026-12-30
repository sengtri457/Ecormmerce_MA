import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/user_profile.dart';
import '../../../widgets/app_image.dart';

class ProfileHeader extends StatelessWidget {
  final UserProfile? profile;
  final int? ordersCount;
  final int? wishlistCount;
  final int? addressesCount;
  final VoidCallback? onEditTap;
  final VoidCallback? onOrdersTap;
  final VoidCallback? onWishlistTap;
  final VoidCallback? onAddressesTap;

  const ProfileHeader({
    super.key,
    required this.profile,
    this.ordersCount,
    this.wishlistCount,
    this.addressesCount,
    this.onEditTap,
    this.onOrdersTap,
    this.onWishlistTap,
    this.onAddressesTap,
  });

  Widget _buildAvatar() {
    final avatarUrl = profile?.avatarUrl.trim() ?? '';
    const fallbackIcon = Center(
      child: Icon(Icons.person, size: 46, color: AppColors.textSecondary),
    );
    return Container(
      width: 92,
      height: 92,
      decoration: const BoxDecoration(
        color: AppColors.surfaceSubtle,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarUrl.isEmpty
          ? fallbackIcon
          : AppImage(
              imagePath: avatarUrl,
              width: 92,
              height: 92,
              fit: BoxFit.cover,
              placeholder: fallbackIcon,
              errorWidget: fallbackIcon,
            ),
    );
  }

  /// The backend sends tiers in capitals, like GOLD.
  static String _sentenceCase(String text) =>
      text[0].toUpperCase() + text.substring(1).toLowerCase();

  @override
  Widget build(BuildContext context) {
    final displayName = (profile != null && profile!.fullName.trim().isNotEmpty)
        ? profile!.fullName.trim()
        : 'Member';
    final displayEmail = profile?.email.trim() ?? '';
    final displayTier = (profile != null && profile!.tier.trim().isNotEmpty)
        ? _sentenceCase(profile!.tier.trim())
        : 'Member';

    final resolvedOrders = ordersCount ?? profile?.ordersCount ?? 0;
    final resolvedWishlist = wishlistCount ?? profile?.wishlistCount ?? 0;
    final resolvedAddresses =
        addressesCount ??
        profile?.addressesCount ??
        profile?.addresses.length ??
        0;

    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      child: Column(
        children: [
          Center(
            child: Semantics(
              button: onEditTap != null,
              label: 'Edit profile',
              child: GestureDetector(
                onTap: onEditTap,
                child: Stack(
                  children: [
                    _buildAvatar(),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.black,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.edit,
                          size: 14,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            displayName,
            textAlign: TextAlign.center,
            style: AppTypography.displayMedium,
          ),
          if (displayEmail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              displayEmail,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              displayTier,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _statItem('Orders', '$resolvedOrders', onTap: onOrdersTap),
              Container(height: 30, width: 1, color: AppColors.border),
              _statItem('Wishlist', '$resolvedWishlist', onTap: onWishlistTap),
              Container(height: 30, width: 1, color: AppColors.border),
              _statItem(
                'Addresses',
                '$resolvedAddresses',
                onTap: onAddressesTap,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, {VoidCallback? onTap}) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          Text(value, style: AppTypography.headingMedium),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return Expanded(child: content);
    }
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: content,
      ),
    );
  }
}
