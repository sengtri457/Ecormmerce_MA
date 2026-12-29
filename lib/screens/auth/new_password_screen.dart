import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/di/app_scope.dart';
import '../../helpers/app_colors.dart';
import '../../helpers/app_typography.dart';
import '../../helpers/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/atelier_wordmark.dart';

/// Opened by a password reset link or from account settings for email accounts.
class NewPasswordScreen extends StatefulWidget {
  final bool isChangePassword;

  const NewPasswordScreen({super.key, this.isChangePassword = false});

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _confirmFocus = FocusNode();

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final auth = AppScope.of(context).authController;
    if (widget.isChangePassword &&
        auth.userProfile != null &&
        !auth.userProfile!.hasPasswordLogin) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final messenger = ScaffoldMessenger.of(context);
    final saved = await auth.updatePassword(_passwordController.text);
    if (!mounted) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? (widget.isChangePassword
                      ? 'Password updated.'
                      : 'Password changed. You are signed in.')
                : (auth.errorMessage ?? 'Unable to change your password.'),
          ),
          backgroundColor: saved ? AppColors.black : AppColors.alertRed,
        ),
      );
    if (!saved) return;
    TextInput.finishAutofillContext();
    if (widget.isChangePassword && Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).authController;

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
            final isDisabledForGoogleOnly =
                widget.isChangePassword &&
                auth.userProfile != null &&
                !auth.userProfile!.hasPasswordLogin;

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  onDisposeAction: AutofillContextAction.cancel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.isChangePassword
                            ? 'Change password'
                            : 'New password',
                        style: AppTypography.displayLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Choose a new password for ${auth.sessionUser?.email ?? 'your account'}',
                        style: AppTypography.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 32),
                      AppTextField(
                        label: 'New Password',
                        hint: '••••••••',
                        controller: _passwordController,
                        isPassword: true,
                        autofillHints: const [AutofillHints.newPassword],
                        textInputAction: TextInputAction.next,
                        onFieldSubmitted: (_) => _confirmFocus.requestFocus(),
                        helperText: 'At least 8 characters, no spaces',
                        validator: (v) => Validators.password(v),
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: 'Confirm Password',
                        hint: '••••••••',
                        controller: _confirmController,
                        focusNode: _confirmFocus,
                        isPassword: true,
                        autofillHints: const [AutofillHints.newPassword],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) {
                          if (!auth.isLoading && !isDisabledForGoogleOnly) {
                            _save();
                          }
                        },
                        validator: (v) => Validators.confirmPassword(
                          v,
                          _passwordController.text,
                        ),
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        text: 'SAVE PASSWORD',
                        isLoading: auth.isLoading,
                        onPressed: auth.isLoading || isDisabledForGoogleOnly
                            ? null
                            : _save,
                      ),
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
