import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/order_models.dart';
import '../../models/storefront_models.dart';
import '../../services/mock_data_service.dart';
import '../../widgets/app_button.dart';
import '../orders/order_history_screen.dart';
import 'edit_profile_screen.dart';
import 'saved_addresses_screen.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_login_prompt.dart';
import 'widgets/profile_menu_item.dart';

class UserProfileScreen extends StatelessWidget {
  final VoidCallback? onBack;

  const UserProfileScreen({super.key, this.onBack});

  void _handleBack(BuildContext context) {
    if (onBack != null) {
      onBack!();
    } else {
      Navigator.maybePop(context);
    }
  }

  void _openOrderHistory(
    BuildContext context, {
    OrderStatus? initialStatusFilter,
    String title = 'ORDER HISTORY',
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderHistoryScreen(
          initialStatusFilter: initialStatusFilter,
          title: title,
        ),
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

  Future<void> _launchContactUri(BuildContext context, Uri uri) async {
    final messenger = ScaffoldMessenger.of(context);
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unable to open contact app on this device.'),
            backgroundColor: AppColors.alertRed,
          ),
        );
    }
  }

  void _copyValue(BuildContext context, String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '$label copied.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: AppColors.black,
        ),
      );
  }

  void _showConciergeSheet(BuildContext context, PublicStoreSettings settings) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CUSTOMER CONCIERGE',
                style: AppTypography.headingSmall.copyWith(letterSpacing: 1.2),
              ),
              const SizedBox(height: 6),
              Text(
                'Reach ${settings.storeName} support for order inquiries, sizing help, or refund assistance.',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              _contactTile(
                context: ctx,
                icon: Icons.email_outlined,
                label: 'Email',
                value: settings.supportEmail,
                onTap: () => _launchContactUri(
                  ctx,
                  Uri(scheme: 'mailto', path: settings.supportEmail),
                ),
                onCopy: () =>
                    _copyValue(ctx, 'Support email', settings.supportEmail),
              ),
              const SizedBox(height: 10),
              _contactTile(
                context: ctx,
                icon: Icons.phone_outlined,
                label: 'Phone',
                value: settings.supportPhone,
                onTap: () => _launchContactUri(
                  ctx,
                  Uri(scheme: 'tel', path: settings.supportPhone),
                ),
                onCopy: () =>
                    _copyValue(ctx, 'Support phone', settings.supportPhone),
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

  Widget _contactTile({
    required BuildContext context,
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
    required VoidCallback onCopy,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.black),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: AppTypography.badge.copyWith(
                      fontSize: 9,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.copy_outlined, size: 18),
              tooltip: 'Copy $label',
              onPressed: onCopy,
            ),
          ],
        ),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'REFUND POLICY',
                style: AppTypography.headingSmall.copyWith(letterSpacing: 1.2),
              ),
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
                        fontWeight: FontWeight.w800,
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

  void _showPrivacySheet(BuildContext context, PublicStoreSettings settings) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'PRIVACY & SECURITY',
                style: AppTypography.headingSmall.copyWith(letterSpacing: 1.2),
              ),
              const SizedBox(height: 12),
              _policyBullet(
                'Session Security',
                'Authentication tokens are managed securely through Supabase Auth and automatically refreshed.',
              ),
              const SizedBox(height: 10),
              _policyBullet(
                'Payment Privacy',
                'All v1 orders are processed via Bakong KHQR. ${settings.storeName} does not store card numbers on file.',
              ),
              const SizedBox(height: 10),
              _policyBullet(
                'Account Data',
                'Your shipping addresses, wishlist, and order history are scoped privately to your account.',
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

  Widget _policyBullet(String title, String description) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.headingSmall.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog(BuildContext context, MockDataService mockService) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.white,
        title: Text('LOG OUT', style: AppTypography.headingSmall),
        content: Text(
          'Are you sure you want to log out?',
          style: AppTypography.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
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
            onPressed: () async {
              final deps = AppScope.of(context);
              Navigator.pop(ctx);
              if (deps.authController.isLoggedIn) {
                await deps.authController.signOut();
              }
              mockService.logout();
            },
            child: Text(
              'LOG OUT',
              style: AppTypography.badge.copyWith(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mockService = MockDataService();
    final deps = AppScope.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _handleBack(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surfaceLight,
        appBar: AppBar(
          backgroundColor: AppColors.white,
          elevation: 0,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.black,
              size: 18,
            ),
            tooltip: 'Back',
            onPressed: () => _handleBack(context),
          ),
          title: Text(
            'ACCOUNT',
            style: AppTypography.headingSmall.copyWith(letterSpacing: 1.2),
          ),
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            mockService,
            deps.authController,
            deps.wishlistController,
            deps.addressController,
            deps.storefrontController,
          ]),
          builder: (context, _) {
            final isLoggedIn =
                deps.authController.isLoggedIn || mockService.isLoggedIn;
            if (!isLoggedIn) {
              return const ProfileLoginPrompt();
            }

            final profile =
                deps.authController.userProfile ?? mockService.userProfile;
            final settings = deps.storefrontController.settings;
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
                      initialStatusFilter: OrderStatus.paid,
                      title: 'INVOICES & RECEIPTS',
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
                  const SizedBox(height: 12),
                  _sectionHeader('SERVICES & SUPPORT'),
                  ProfileMenuItem(
                    icon: Icons.chat_bubble_outline,
                    title: 'Customer Concierge',
                    subtitle: settings.supportEmail,
                    onTap: () => _showConciergeSheet(context, settings),
                  ),
                  _divider(),
                  ProfileMenuItem(
                    icon: Icons.assignment_return_outlined,
                    title: 'Refund Policy',
                    subtitle: '${settings.refundWindowDays}-day refund window',
                    onTap: () => _showRefundPolicySheet(context, settings),
                  ),
                  _divider(),
                  ProfileMenuItem(
                    icon: Icons.verified_user_outlined,
                    title: 'Privacy & Security',
                    subtitle: 'Account security & store policies',
                    onTap: () => _showPrivacySheet(context, settings),
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: OutlinedButton(
                      onPressed: () => _showLogoutDialog(context, mockService),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        side: const BorderSide(
                          color: AppColors.alertRed,
                          width: 1.0,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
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
                  const SizedBox(height: 110),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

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
