import 'package:flutter/material.dart';
import '../../../helpers/app_colors.dart';
import '../../../helpers/app_dimensions.dart';
import '../../../helpers/app_typography.dart';
import '../../../helpers/validators.dart';
import '../../../models/user_profile.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_text_field.dart';
import '../../../widgets/sheet_handle.dart';

class AddressFormBottomSheet extends StatefulWidget {
  final UserAddress? existing;

  /// Fills in the name and phone of a new address.
  final UserProfile? profile;
  final Future<String?> Function(UserAddress draft) onSave;

  const AddressFormBottomSheet({
    super.key,
    this.existing,
    this.profile,
    required this.onSave,
  });

  static Future<bool?> show(
    BuildContext context, {
    UserAddress? existing,
    UserProfile? profile,
    required Future<String?> Function(UserAddress draft) onSave,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddressFormBottomSheet(
        existing: existing,
        profile: profile,
        onSave: onSave,
      ),
    );
  }

  @override
  State<AddressFormBottomSheet> createState() => _AddressFormBottomSheetState();
}

class _AddressFormBottomSheetState extends State<AddressFormBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _labelCtrl;
  late final TextEditingController _recipientCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _countryCtrl;
  late final TextEditingController _postalCodeCtrl;
  late bool _isDefault;
  bool _isSubmitting = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelCtrl = TextEditingController(text: e?.label ?? '');
    _recipientCtrl = TextEditingController(
      text: e?.recipientName ?? widget.profile?.fullName ?? '',
    );
    _phoneCtrl = TextEditingController(
      text: e?.phone ?? widget.profile?.phoneNumber ?? '',
    );
    _streetCtrl = TextEditingController(text: e?.street ?? '');
    _cityCtrl = TextEditingController(text: e?.city ?? '');
    _countryCtrl = TextEditingController(text: e?.country ?? '');
    _postalCodeCtrl = TextEditingController(text: e?.postalCode ?? '');
    _isDefault = e?.isDefault ?? false;
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _streetCtrl.dispose();
    _cityCtrl.dispose();
    _countryCtrl.dispose();
    _postalCodeCtrl.dispose();
    super.dispose();
  }

  String? _validateRequiredMax(
    String? value, {
    required String fieldName,
    int? maxLength,
  }) {
    final req = Validators.required(value, fieldName: fieldName);
    if (req != null) return req;
    if (maxLength != null && value!.trim().length > maxLength) {
      return '$fieldName must not exceed $maxLength characters';
    }
    return null;
  }

  Future<void> _handleSubmit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    final postal = _postalCodeCtrl.text.trim();
    final draft = UserAddress(
      id: widget.existing?.id ?? '',
      label: _labelCtrl.text.trim(),
      recipientName: _recipientCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      street: _streetCtrl.text.trim(),
      city: _cityCtrl.text.trim(),
      country: _countryCtrl.text.trim(),
      postalCode: postal.isNotEmpty ? postal : null,
      isDefault: _isDefault,
      latitude: widget.existing?.latitude,
      longitude: widget.existing?.longitude,
    );

    final error = await widget.onSave(draft);
    if (!mounted) return;

    if (error != null && error.isNotEmpty) {
      setState(() {
        _isSubmitting = false;
        _submitError = error;
      });
      return;
    }

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: AutofillGroup(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SheetHandle(),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isEditing ? 'Edit address' : 'Add new address',
                          style: AppTypography.headingMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close, color: AppColors.black),
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(color: AppColors.border, height: 1),
                  const SizedBox(height: 16),
                  if (_submitError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: AppColors.alertRed.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.alertRed.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _submitError!,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.alertRed,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  AppTextField(
                    label: 'Label',
                    hint: 'Home, Office, etc.',
                    controller: _labelCtrl,
                    textInputAction: TextInputAction.next,
                    validator: (v) => _validateRequiredMax(
                      v,
                      fieldName: 'Label',
                      maxLength: 50,
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Recipient Name',
                    hint: 'Full name',
                    controller: _recipientCtrl,
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.next,
                    validator: (v) => _validateRequiredMax(
                      v,
                      fieldName: 'Recipient name',
                      maxLength: 100,
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Phone Number',
                    hint: '+855 12 345 678',
                    controller: _phoneCtrl,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    textInputAction: TextInputAction.next,
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      final err = Validators.phone(v, isRequired: true);
                      if (err != null) return err;
                      if (v!.trim().length > 30) {
                        return 'Phone number must not exceed 30 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Street Address',
                    hint: 'Street, building, apartment',
                    controller: _streetCtrl,
                    autofillHints: const [AutofillHints.fullStreetAddress],
                    textInputAction: TextInputAction.next,
                    validator: (v) =>
                        _validateRequiredMax(v, fieldName: 'Street address'),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AppTextField(
                          label: 'City',
                          hint: 'e.g. Phnom Penh',
                          controller: _cityCtrl,
                          autofillHints: const [AutofillHints.addressCity],
                          textInputAction: TextInputAction.next,
                          validator: (v) => _validateRequiredMax(
                            v,
                            fieldName: 'City',
                            maxLength: 100,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTextField(
                          label: 'Country',
                          hint: 'e.g. Cambodia',
                          controller: _countryCtrl,
                          autofillHints: const [AutofillHints.countryName],
                          textInputAction: TextInputAction.next,
                          validator: (v) => _validateRequiredMax(
                            v,
                            fieldName: 'Country',
                            maxLength: 100,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Postal Code (Optional)',
                    hint: 'e.g. 12000',
                    controller: _postalCodeCtrl,
                    autofillHints: const [AutofillHints.postalCode],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) {
                      if (!_isSubmitting) _handleSubmit();
                    },
                    validator: (v) {
                      if (v != null && v.trim().length > 20) {
                        return 'Postal code must not exceed 20 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    activeThumbColor: AppColors.black,
                    title: Text(
                      'Set as default shipping address',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: _isDefault,
                    onChanged: _isSubmitting
                        ? null
                        : (val) => setState(() => _isDefault = val),
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    text: isEditing ? 'UPDATE ADDRESS' : 'SAVE ADDRESS',
                    isLoading: _isSubmitting,
                    onPressed: _isSubmitting ? null : _handleSubmit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
