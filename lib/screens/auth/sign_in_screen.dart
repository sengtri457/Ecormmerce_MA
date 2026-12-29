import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/atelier_wordmark.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/min_tap_area.dart';
import '../main_nav_screen.dart';
import 'sign_up_screen.dart';
import 'widgets/google_sign_in_button.dart';

class SignInScreen extends StatefulWidget {
  final bool returnOnSuccess;

  const SignInScreen({super.key, this.returnOnSuccess = false});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _isGoogleSigningIn = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = AppScope.of(context).authController;
    final success = await auth.signIn(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(auth.errorMessage ?? 'Unable to sign in.'),
          backgroundColor: AppColors.alertRed,
        ),
      );
      return;
    }

    TextInput.finishAutofillContext();
    if (widget.returnOnSuccess && Navigator.canPop(context)) {
      Navigator.pop(context, true);
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavScreen()),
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
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainNavScreen()),
    );
  }

  Future<void> _openSignUp() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SignUpScreen(returnOnSuccess: widget.returnOnSuccess),
      ),
    );
    if (created == true && widget.returnOnSuccess && mounted) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _handleForgotPassword() async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ResetPasswordDialog(initialEmail: _emailController.text),
    );
    if (email == null || !mounted) return;

    final auth = AppScope.of(context).authController;
    final sent = await auth.resetPassword(email);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'We sent a reset link to $email. Open it on this device.'
              : (auth.errorMessage ?? 'Unable to send reset email.'),
        ),
        backgroundColor: sent ? AppColors.black : AppColors.alertRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          onPressed: () => Navigator.maybePop(context),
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
                  // Offer to save the password only after a real sign-in.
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
                              'Sign In',
                              style: AppTypography.displayLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Enter your credentials to continue',
                              style: AppTypography.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 36),
                          ],
                        ),
                      ),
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
                        // Skips the "Forgot?" link between the two fields.
                        onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                        validator: Validators.email,
                      ),
                      AppTextField(
                        label: 'Password',
                        hint: '••••••••',
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        isPassword: true,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!auth.isLoading) _handleSignIn();
                        },
                        validator: (value) =>
                            Validators.required(value, fieldName: 'Password'),
                        rightAction: InkWell(
                          onTap: auth.isLoading ? null : _handleForgotPassword,
                          child: MinTapArea(
                            alignment: AlignmentDirectional.bottomEnd,
                            child: Text(
                              'Forgot?',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.black,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: 'SIGN IN',
                        isLoading: auth.isLoading && !_isGoogleSigningIn,
                        onPressed: auth.isLoading ? null : _handleSignIn,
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
                      const SizedBox(height: 28),
                      Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              "Don't have an account? ",
                              style: AppTypography.bodyMedium,
                            ),
                            InkWell(
                              onTap: _openSignUp,
                              child: MinTapArea(
                                child: Text(
                                  'Sign Up',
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

class _ResetPasswordDialog extends StatefulWidget {
  final String initialEmail;

  const _ResetPasswordDialog({required this.initialEmail});

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _emailController = TextEditingController(
    text: widget.initialEmail,
  );

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, _emailController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text('Reset password', style: AppTypography.headingMedium),
      content: Form(
        key: _formKey,
        child: AppTextField(
          label: 'Email Address',
          hint: 'name@example.com',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => _submit(),
          validator: Validators.email,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'CANCEL',
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(
            'SEND LINK',
            style: AppTypography.bodySmall.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.black,
            ),
          ),
        ),
      ],
    );
  }
}
