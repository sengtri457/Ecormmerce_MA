import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/order_models.dart';
import '../../models/storefront_models.dart';
import '../../widgets/app_button.dart';
import '../../widgets/contact_sheet.dart';
import '../../widgets/policy_sheets.dart';
import '../../widgets/sheet_handle.dart';
import '../auth/new_password_screen.dart';
import '../orders/order_history_screen.dart';
import '../refunds/my_refunds_screen.dart';
import 'edit_profile_screen.dart';
import 'saved_addresses_screen.dart';
import '../wishlist/wishlist_screen.dart';
import 'widgets/delete_account_dialog.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_login_prompt.dart';
import 'widgets/profile_menu_item.dart';

class UserProfileScreen extends StatelessWidget {
  final VoidCallback? onNavigateToWishlist;
  final bool showBackButton;

  const UserProfileScreen({
    super.key,
    this.onNavigateToWishlist,
    this.showBackButton = true,
  });

  void _openWishlist(BuildContext context) {
    if (onNavigateToWishlist != null) {
      onNavigateToWishlist!();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const WishlistScreen()),
      );
    }
  }

  void _openOrderHistory(
    BuildContext context, {
    OrderFilter initialFilter = OrderFilter.all,
    String title = 'ORDER HISTORY',
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            OrderHistoryScreen(initialFilter: initialFilter, title: title),
      ),
    );
  }

  void _openEditProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
  }

  void _openSavedAddresses(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SavedAddressesScreen()),
    );
  }

  void _openChangePassword(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NewPasswordScreen(isChangePassword: true),
      ),
    );
  }

  void _showRefundPolicySheet(
    BuildContext context,
    PublicStoreSettings settings,
  ) {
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
              Text('Refund policy', style: AppTypography.headingMedium),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${settings.refundWindowDays} Days Refund Window',
                      style: AppTypography.headingSmall.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      settings.refundPolicySummary,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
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

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log out', style: AppTypography.headingMedium),
        content: Text(
          'Are you sure you want to log out?',
          style: AppTypography.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'CANCEL',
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
            onPressed: () async {
              final deps = AppScope.of(context);
              Navigator.pop(ctx);
              await deps.authController.signOut();
            },
            child: Text(
              'LOG OUT',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteAccountDialog(
        authController: AppScope.of(context).authController,
      ),
    );
    if (deleted != true) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Your account was deleted.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: showBackButton
            ? IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: AppColors.black,
                  size: 18,
                ),
                tooltip: 'Back',
                onPressed: () => Navigator.maybePop(context),
              )
            : null,
        title: Text(
          'ACCOUNT',
          style: AppTypography.headingSmall.copyWith(letterSpacing: 1.2),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          deps.authController,
          deps.wishlistController,
          deps.addressController,
          deps.storefrontController,
        ]),
        builder: (context, _) {
          final settings = deps.storefrontController.settings;
          if (!deps.authController.isLoggedIn) {
            return SingleChildScrollView(
              child: Column(
                children: [
                  const ProfileLoginPrompt(),
                  ..._supportSection(context, settings),
                  SizedBox(height: MediaQuery.paddingOf(context).bottom + 32),
                ],
              ),
            );
          }

          final profile = deps.authController.userProfile;
          final ordersCount = profile?.ordersCount ?? 0;
          final wishlistCount = deps.wishlistController.hasLoaded
              ? deps.wishlistController.count
              : (profile?.wishlistCount ?? 0);
          final addressesCount = deps.addressController.hasLoaded
              ? deps.addressController.addresses.length
              : (profile?.addressesCount ?? profile?.addresses.length ?? 0);

          return SingleChildScrollView(
            child: Column(
              children: [
                ProfileHeader(
                  profile: profile,
                  ordersCount: ordersCount,
                  wishlistCount: wishlistCount,
                  addressesCount: addressesCount,
                  onEditTap: () => _openEditProfile(context),
                  onOrdersTap: () => _openOrderHistory(context),
                  onWishlistTap: () => _openWishlist(context),
                  onAddressesTap: () => _openSavedAddresses(context),
                ),
                const SizedBox(height: 12),
                _sectionHeader('ORDERS & PURCHASES'),
                ProfileMenuItem(
                  icon: Icons.local_shipping_outlined,
                  title: 'Order History',
                  subtitle: 'View orders, pay pending, or request refund',
                  onTap: () => _openOrderHistory(context),
                ),
                _divider(),
                ProfileMenuItem(
                  icon: Icons.receipt_long_outlined,
                  title: 'Invoices & Receipts',
                  subtitle: 'Paid orders and payment references',
                  onTap: () => _openOrderHistory(
                    context,
                    initialFilter: OrderFilter.receipts,
                    title: 'INVOICES & RECEIPTS',
                  ),
                ),
                _divider(),
                ProfileMenuItem(
                  icon: Icons.assignment_return_outlined,
                  title: 'My Refunds',
                  subtitle: 'Follow the refunds you asked for',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MyRefundsScreen()),
                  ),
                ),
                const SizedBox(height: 12),
                _sectionHeader('ACCOUNT SETTINGS'),
                ProfileMenuItem(
                  icon: Icons.person_outline,
                  title: 'Personal Information',
                  subtitle: 'Name, email, phone number',
                  onTap: () => _openEditProfile(context),
                ),
                _divider(),
                ProfileMenuItem(
                  icon: Icons.location_on_outlined,
                  title: 'Saved Addresses',
                  subtitle: '$addressesCount saved locations',
                  onTap: () => _openSavedAddresses(context),
                ),
                if (profile != null && profile.hasPasswordLogin) ...[
                  _divider(),
                  ProfileMenuItem(
                    icon: Icons.lock_outline,
                    title: 'Change Password',
                    subtitle: 'Update your account password',
                    onTap: () => _openChangePassword(context),
                  ),
                ],
                const SizedBox(height: 12),
                ..._supportSection(context, settings),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: OutlinedButton(
                    onPressed: () => _showLogoutDialog(context),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: const BorderSide(
                        color: AppColors.alertRed,
                        width: 1.0,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    child: Text(
                      'LOG OUT',
                      style: AppTypography.button.copyWith(
                        color: AppColors.alertRed,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _deleteAccount(context),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: Text(
                    'Delete account',
                    style: AppTypography.bodyMedium.copyWith(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
                SizedBox(height: MediaQuery.paddingOf(context).bottom + 32),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _supportSection(
    BuildContext context,
    PublicStoreSettings settings,
  ) => [
    _sectionHeader('SERVICES & SUPPORT'),
    ProfileMenuItem(
      icon: Icons.chat_bubble_outline,
      title: 'Contact Us',
      subtitle: settings.supportEmail,
      onTap: () => showContactSheet(context, settings),
    ),
    _divider(),
    ProfileMenuItem(
      icon: Icons.policy_outlined,
      title: 'Refund Policy',
      subtitle: '${settings.refundWindowDays}-day refund window',
      onTap: () => _showRefundPolicySheet(context, settings),
    ),
    _divider(),
    ProfileMenuItem(
      icon: Icons.verified_user_outlined,
      title: 'Privacy & Security',
      subtitle: 'Account security & store policies',
      onTap: () => showPrivacySheet(context, settings),
    ),
  ];

  Widget _sectionHeader(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Text(
        title,
        style: AppTypography.formLabel.copyWith(
          color: AppColors.textSecondary,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _divider() {
    return const Divider(
      height: 1,
      indent: 56,
      endIndent: 20,
      color: AppColors.border,
    );
  }
}
