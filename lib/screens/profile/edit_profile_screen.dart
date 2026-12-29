import 'package:flutter/material.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../models/user_profile.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/app_wireframe.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _avatarController = TextEditingController();
  bool _didInit = false;
  bool _isReady = false;
  String? _loadError;
  bool _showAvatarField = false;
  bool _avatarLoadFailed = false;
  String _previewUrl = '';
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInit) return;
    _didInit = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  /// Saving sends every field, so the form must start from the server's values.
  /// The stored profile can be a stand-in without a phone number or photo.
  Future<void> _load() async {
    setState(() => _loadError = null);
    final authController = AppScope.of(context).authController;
    final loaded = await authController.refreshProfile();
    if (!mounted) return;
    final profile = authController.userProfile;
    setState(() {
      if (!loaded || profile == null) {
        _loadError = authController.errorMessage ?? 'Please try again.';
        return;
      }
      _nameController.text = profile.fullName;
      _phoneController.text = profile.phoneNumber;
      _avatarController.text = _previewUrl = profile.avatarUrl;
      _avatarLoadFailed = false;
      _isReady = true;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _avatarController.dispose();
    super.dispose();
  }

  ImageProvider? _avatarProvider(String url) {
    final clean = url.trim();
    if (clean.isEmpty) return null;
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      return NetworkImage(clean);
    }
    return null;
  }

  String? _validateAvatarUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return 'Enter a valid http or https URL.';
    }
    return null;
  }

  void _previewAvatar() {
    if (_validateAvatarUrl(_avatarController.text) != null) {
      _formKey.currentState?.validate();
      return;
    }
    setState(() {
      _previewUrl = _avatarController.text;
      _avatarLoadFailed = false;
    });
  }

  String _signInMethodLabel(UserProfile profile) {
    final hasEmail = profile.hasPasswordLogin;
    final hasGoogle = profile.isGoogleLinked;
    if (hasEmail && hasGoogle) return 'Email & Google';
    if (hasGoogle) return 'Google';
    if (hasEmail) return 'Email';
    return 'Other';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _errorMessage = null);

    final authController = AppScope.of(context).authController;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    final ok = await authController.updateProfile(
      fullName: _nameController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      avatarUrl: _avatarController.text.trim(),
    );
    if (!mounted) return;

    if (ok) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Profile updated.',
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.black,
          ),
        );
      navigator.pop(true);
    } else {
      final msg = authController.errorMessage ?? 'Unable to update profile.';
      setState(() => _errorMessage = msg);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              msg,
              style: AppTypography.bodySmall.copyWith(color: AppColors.white),
            ),
            backgroundColor: AppColors.alertRed,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authController = AppScope.of(context).authController;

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
          'EDIT PROFILE',
          style: AppTypography.headingSmall.copyWith(
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: authController,
        builder: (context, _) {
          if (_loadError case final error?) return _buildLoadError(error);
          if (!_isReady) return AppWireframe.list();
          final profile = authController.userProfile;
          final avatarProvider = _avatarProvider(_previewUrl);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 44,
                      backgroundColor: AppColors.surfaceSubtle,
                      backgroundImage: avatarProvider,
                      onBackgroundImageError: avatarProvider != null
                          ? (_, _) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && !_avatarLoadFailed) {
                                  setState(() => _avatarLoadFailed = true);
                                }
                              });
                            }
                          : null,
                      child: avatarProvider == null || _avatarLoadFailed
                          ? const Icon(
                              Icons.person,
                              size: 44,
                              color: AppColors.textSecondary,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (profile != null) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          _infoRow('Email', profile.email),
                          const SizedBox(height: 8),
                          _infoRow(
                            'Membership Tier',
                            profile.tier.isNotEmpty ? profile.tier : 'Member',
                          ),
                          const SizedBox(height: 8),
                          _infoRow(
                            'Sign-in Method',
                            _signInMethodLabel(profile),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        AppTextField(
                          label: 'Full Name *',
                          hint: 'Your full name',
                          controller: _nameController,
                          maxLength: 100,
                          textCapitalization: TextCapitalization.words,
                          validator: (value) {
                            final trimmed = value?.trim() ?? '';
                            if (trimmed.isEmpty) {
                              return 'Full name is required.';
                            }
                            if (trimmed.length < 2) {
                              return 'Full name must be at least 2 characters.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        AppTextField(
                          label: 'Phone Number',
                          hint: '+855 12 345 678',
                          controller: _phoneController,
                          maxLength: 30,
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 8),
                        if (!_showAvatarField)
                          TextButton(
                            onPressed: () =>
                                setState(() => _showAvatarField = true),
                            child: Text(
                              'Use Custom Avatar URL',
                              style: AppTypography.bodySmall.copyWith(
                                fontWeight: FontWeight.w600,
                                color: AppColors.black,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          )
                        else ...[
                          const SizedBox(height: 8),
                          AppTextField(
                            label: 'Avatar URL',
                            hint: 'https://example.com/avatar.jpg',
                            controller: _avatarController,
                            maxLength: 2048,
                            keyboardType: TextInputType.url,
                            validator: _validateAvatarUrl,
                          ),
                          const SizedBox(height: 8),
                          AppButton.outlined(
                            text: 'PREVIEW',
                            height: 44,
                            onPressed: _previewAvatar,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.alertRed.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.alertRed.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.alertRed,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  AppButton(
                    text: 'SAVE CHANGES',
                    isLoading: authController.isLoading,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLoadError(String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: AppColors.placeholder,
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load your profile',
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
            AppButton(text: 'RETRY', onPressed: _load),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
