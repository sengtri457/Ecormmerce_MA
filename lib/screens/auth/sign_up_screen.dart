import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_dimensions.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/atelier_wordmark.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/min_tap_area.dart';
import '../../widgets/policy_sheets.dart';
import '../main_nav_screen.dart';
import 'widgets/google_sign_in_button.dart';

class SignUpScreen extends StatefulWidget {
  final bool returnOnSuccess;

  const SignUpScreen({super.key, this.returnOnSuccess = false});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _confirmPasswordFocus = FocusNode();
  bool _agreeTerms = false;
  bool _isGoogleSigningIn = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _confirmPasswordFocus.dispose();
    super.dispose();
  }

  Future<void> _handleSignUp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final termsError = Validators.acceptedTerms(_agreeTerms);
    if (termsError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(termsError),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    final auth = AppScope.of(context).authController;
    final result = await auth.signUp(
      fullName: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage ?? 'Unable to create account.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    TextInput.finishAutofillContext();
    if (result.requiresEmailConfirmation) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created! Please check your email to verify before signing in.',
          ),
          backgroundColor: AppColors.black,
        ),
      );
      Navigator.pop(context);
      return;
    }

    if (widget.returnOnSuccess && Navigator.canPop(context)) {
      Navigator.pop(context, true);
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainNavScreen()),
      (route) => false,
    );
  }

  Future<void> _handleGoogleSignIn() async {
    final auth = AppScope.of(context).authController;
    setState(() => _isGoogleSigningIn = true);
    bool success = false;
    try {
      success = await auth.signInWithGoogle();
    } finally {
      if (mounted) setState(() => _isGoogleSigningIn = false);
    }

    if (!mounted) return;
    if (!success) {
      final error = auth.errorMessage;
      if (error != null && error.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), backgroundColor: AppColors.alertRed),
        );
      }
      return;
    }

    if (widget.returnOnSuccess && Navigator.canPop(context)) {
      Navigator.pop(context, true);
      return;
    }
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainNavScreen()),
      (route) => false,
    );
  }

  Widget _policyLink(String text, VoidCallback? onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        text,
        style: AppTypography.bodySmall.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.black,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storefront = AppScope.of(context).storefrontController;
    final termsStyle = AppTypography.bodySmall.copyWith(
      color: AppColors.textSecondary,
    );
    final scope = AppScope.of(context);
    final auth = scope.authController;
    final showGoogleSignIn = scope.config.hasGoogleSignInConfig;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 18,
            color: AppColors.black,
          ),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: const AtelierWordmark(),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: auth,
          builder: (context, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  // Offer to save the password only for a created account.
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.center,
                        child: Column(
                          children: [
                            Text(
                              'Create Account',
                              style: AppTypography.displayLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Join ${AppScope.of(context).storefrontController.settings.storeName} for exclusive privileges and curated edits',
                              style: AppTypography.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ),
                      AppTextField(
                        label: 'Full Name',
                        hint: 'Dara Sok',
                        controller: _nameController,
                        autofillHints: const [AutofillHints.name],
                        textInputAction: TextInputAction.next,
                        validator: (v) =>
                            Validators.required(v, fieldName: 'Full Name'),
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Email Address',
                        hint: 'name@example.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [
                          AutofillHints.username,
                          AutofillHints.email,
                        ],
                        textInputAction: TextInputAction.next,
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Password',
                        hint: '••••••••',
                        controller: _passwordController,
                        isPassword: true,
                        autofillHints: const [AutofillHints.newPassword],
                        textInputAction: TextInputAction.next,
                        // Skips the show-password button between the two fields.
                        onFieldSubmitted: (_) =>
                            _confirmPasswordFocus.requestFocus(),
                        helperText: 'At least 8 characters, no spaces',
                        validator: (v) => Validators.password(v),
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Confirm Password',
                        hint: '••••••••',
                        controller: _confirmPasswordController,
                        focusNode: _confirmPasswordFocus,
                        isPassword: true,
                        autofillHints: const [AutofillHints.newPassword],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!auth.isLoading) _handleSignUp();
                        },
                        validator: (v) => Validators.confirmPassword(
                          v,
                          _passwordController.text,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 24,
                            width: 24,
                            child: Checkbox(
                              value: _agreeTerms,
                              semanticLabel:
                                  'I agree to the Terms of Service and Privacy Policy',
                              activeColor: AppColors.black,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.micro,
                                ),
                              ),
                              onChanged: (val) {
                                setState(() => _agreeTerms = val ?? false);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Wrap(
                              children: [
                                Text('I agree to the ', style: termsStyle),
                                _policyLink(
                                  'Terms of Service',
                                  auth.isLoading
                                      ? null
                                      : () => showTermsSheet(
                                          context,
                                          storefront.settings,
                                        ),
                                ),
                                Text(' and ', style: termsStyle),
                                _policyLink(
                                  'Privacy Policy',
                                  auth.isLoading
                                      ? null
                                      : () => showPrivacySheet(
                                          context,
                                          storefront.settings,
                                        ),
                                ),
                                Text('.', style: termsStyle),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: 'CREATE ACCOUNT',
                        isLoading: auth.isLoading && !_isGoogleSigningIn,
                        onPressed: auth.isLoading ? null : _handleSignUp,
                      ),
                      if (showGoogleSignIn) ...[
                        const SizedBox(height: 20),
                        GoogleSignInSection(
                          isLoading: auth.isLoading && _isGoogleSigningIn,
                          onPressed: auth.isLoading
                              ? null
                              : _handleGoogleSignIn,
                        ),
                      ],
                      const SizedBox(height: 20),
                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Already have an account? ',
                              style: AppTypography.bodyMedium,
                            ),
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              child: MinTapArea(
                                child: Text(
                                  'Sign In',
                                  style: AppTypography.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.black,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
