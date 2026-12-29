import 'package:flutter/material.dart';
import '../../../controllers/address_controller.dart';
import '../../../core/di/app_scope.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../models/user_profile.dart';
import '../../../repositories/address_repository.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/min_tap_area.dart';
import '../../widgets/app_wireframe.dart';
import '../../widgets/sticky_bottom_bar.dart';
import '../auth/sign_in_screen.dart';
import 'widgets/address_form_bottom_sheet.dart';

class SavedAddressesScreen extends StatefulWidget {
  final bool selectionMode;
  final String? selectedAddressId;

  const SavedAddressesScreen({
    super.key,
    this.selectionMode = false,
    this.selectedAddressId,
  });

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  bool _didInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;

    final deps = AppScope.of(context);
    if (deps.authController.isLoggedIn &&
        !deps.addressController.hasLoaded &&
        !deps.addressController.isLoading &&
        (deps.addressRepository is! RemoteAddressRepository ||
            deps.config.hasSupabaseConfig)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (deps.authController.isLoggedIn &&
            !deps.addressController.hasLoaded &&
            !deps.addressController.isLoading) {
          deps.addressController.ensureLoaded();
        }
      });
    }
  }

  Future<void> _signInToAddresses() async {
    final deps = AppScope.of(context);
    final signedIn = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const SignInScreen(returnOnSuccess: true),
      ),
    );
    if (signedIn == true && mounted) {
      await deps.addressController.loadAddresses(refresh: true);
    }
  }

  Future<void> _openAddressForm({
    required AddressController controller,
    UserAddress? existing,
  }) async {
    final saved = await AddressFormBottomSheet.show(
      context,
      existing: existing,
      profile: AppScope.of(context).authController.userProfile,
      onSave: (draft) async {
        if (existing != null) {
          final updated = await controller.updateAddress(existing.id, draft);
          return updated != null
              ? null
              : (controller.errorMessage ?? 'Unable to update address.');
        }
        final created = await controller.createAddress(draft);
        return created != null
            ? null
            : (controller.errorMessage ?? 'Unable to save address.');
      },
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              existing != null ? 'Address updated.' : 'Address added.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.black,
          ),
        );
    }
  }

  Future<void> _confirmDelete(
    AddressController controller,
    UserAddress address,
  ) async {
    // The backend keeps the default address, so say what to do instead.
    if (address.isDefault) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              controller.addresses.length == 1
                  ? 'This is your only address. Edit it, or add another one first.'
                  : 'This is your default address. Set another one as default first.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.black,
          ),
        );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete address', style: AppTypography.headingMedium),
        content: Text(
          'Are you sure you want to delete "${address.label}"?',
          style: AppTypography.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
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
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'DELETE',
              style: AppTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final ok = await controller.deleteAddress(address.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Deleted "${address.label}".'
                : (controller.errorMessage ?? 'Unable to delete address.'),
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: ok ? AppColors.black : AppColors.alertRed,
        ),
      );
  }

  Future<void> _setDefault(
    AddressController controller,
    UserAddress address,
  ) async {
    final ok = await controller.setDefaultAddress(address.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '"${address.label}" is now your default address.'
                : (controller.errorMessage ??
                      'Unable to update default address.'),
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          backgroundColor: ok ? AppColors.black : AppColors.alertRed,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final controller = deps.addressController;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: AppColors.black,
            size: 18,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.selectionMode ? 'SELECT ADDRESS' : 'SAVED ADDRESSES',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: deps.authController,
            builder: (context, _) {
              if (!deps.authController.isLoggedIn) {
                return const SizedBox.shrink();
              }
              return IconButton(
                icon: const Icon(Icons.add, color: AppColors.black),
                tooltip: 'Add Address',
                onPressed: () => _openAddressForm(controller: controller),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([deps.authController, controller]),
        builder: (context, _) {
          if (!deps.authController.isLoggedIn) {
            return _buildGuestPrompt();
          }

          if (controller.isLoading && controller.addresses.isEmpty) {
            return AppWireframe.list();
          }

          if (controller.errorMessage != null && controller.addresses.isEmpty) {
            return _buildErrorState(
              controller.errorMessage!,
              () => controller.loadAddresses(refresh: true),
            );
          }

          final addresses = controller.addresses;
          if (addresses.isEmpty) {
            return _buildEmptyState(controller);
          }

          return Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.black,
                  onRefresh: () => controller.loadAddresses(refresh: true),
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: addresses.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final address = addresses[index];
                      return _buildAddressCard(controller, address);
                    },
                  ),
                ),
              ),
              StickyBottomBar(
                children: [
                  AppButton(
                    text: 'ADD NEW ADDRESS',
                    onPressed: () => _openAddressForm(controller: controller),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAddressCard(AddressController controller, UserAddress address) {
    final isSelected =
        widget.selectionMode && widget.selectedAddressId == address.id;

    return Material(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: widget.selectionMode
            ? () => Navigator.pop(context, address)
            : null,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: isSelected ? AppColors.black : AppColors.border,
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          address.label.toUpperCase(),
                          style: AppTypography.headingSmall.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        if (address.isDefault)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.black,
                              borderRadius: BorderRadius.circular(
                                AppRadius.micro,
                              ),
                            ),
                            child: Text(
                              'DEFAULT',
                              style: AppTypography.badge.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.white,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    const Icon(
                      Icons.check_circle,
                      color: AppColors.black,
                      size: 20,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (address.recipientName.isNotEmpty)
                Text(
                  address.recipientName,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (address.phone.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  address.phone,
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                address.formattedAddress,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(color: AppColors.border, height: 1),
              Wrap(
                children: [
                  if (widget.selectionMode)
                    _actionLink(
                      label: 'SELECT',
                      color: AppColors.black,
                      onTap: () => Navigator.pop(context, address),
                    ),
                  if (!address.isDefault)
                    _actionLink(
                      label: 'SET DEFAULT',
                      color: AppColors.textPrimary,
                      onTap: () => _setDefault(controller, address),
                    ),
                  _actionLink(
                    label: 'EDIT',
                    color: AppColors.textPrimary,
                    onTap: () => _openAddressForm(
                      controller: controller,
                      existing: address,
                    ),
                  ),
                  _actionLink(
                    label: 'DELETE',
                    color: AppColors.alertRed,
                    onTap: () => _confirmDelete(controller, address),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionLink({
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: MinTapArea(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: Text(
            label,
            style: AppTypography.badge.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: color,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGuestPrompt() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 48,
              color: AppColors.placeholder,
            ),
            const SizedBox(height: 16),
            Text(
              'Sign in to manage addresses',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Save shipping addresses for faster checkout across sessions.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(text: 'SIGN IN', onPressed: _signInToAddresses),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String message, VoidCallback onRetry) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: AppColors.placeholder,
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load addresses',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 24),
            AppButton(text: 'RETRY', onPressed: onRetry),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(AddressController controller) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.location_on_outlined,
                size: 36,
                color: AppColors.placeholder,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No saved addresses',
              textAlign: TextAlign.center,
              style: AppTypography.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Add a shipping address to speed up your checkout experience.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall,
            ),
            const SizedBox(height: 28),
            AppButton(
              text: 'ADD NEW ADDRESS',
              onPressed: () => _openAddressForm(controller: controller),
            ),
          ],
        ),
      ),
    );
  }
}
