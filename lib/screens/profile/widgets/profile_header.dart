import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/user_profile.dart';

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

  ImageProvider? _getAvatarProvider(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final clean = url.trim();
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return NetworkImage(clean);
    }
    final assetPath = clean.startsWith('/') ? clean.substring(1) : clean;
    return AssetImage(assetPath);
  }

  @override
  Widget build(BuildContext context) {
    final displayName =
        (profile != null && profile!.fullName.trim().isNotEmpty)
        ? profile!.fullName.trim().toUpperCase()
        : 'MEMBER';
    final displayEmail = profile?.email.trim() ?? '';
    final displayTier = (profile != null && profile!.tier.trim().isNotEmpty)
        ? profile!.tier.trim().toUpperCase()
        : 'MEMBER';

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
              label: 'Edit Profile',
              child: GestureDetector(
                onTap: onEditTap,
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 46,
                      backgroundColor: AppColors.surfaceSubtle,
                      backgroundImage:
                          (profile != null && profile!.avatarUrl.isNotEmpty)
                          ? _getAvatarProvider(profile!.avatarUrl)
                          : null,
                      onBackgroundImageError:
                          (profile != null && profile!.avatarUrl.isNotEmpty)
                          ? (_, _) {}
                          : null,
                      child: (profile == null || profile!.avatarUrl.isEmpty)
                          ? const Icon(
                              Icons.person,
                              size: 46,
                              color: AppColors.textSecondary,
                            )
                          : null,
                    ),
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
            style: AppTypography.headingLarge.copyWith(letterSpacing: 1.2),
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
              style: AppTypography.badge.copyWith(
                letterSpacing: 1.0,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _statItem('ORDERS', '$resolvedOrders', onTap: onOrdersTap),
              Container(height: 30, width: 1, color: AppColors.border),
              _statItem('WISHLIST', '$resolvedWishlist', onTap: onWishlistTap),
              Container(height: 30, width: 1, color: AppColors.border),
              _statItem(
                'ADDRESSES',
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
          Text(
            value,
            style: AppTypography.headingMedium.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTypography.badge.copyWith(
                color: AppColors.textSecondary,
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
