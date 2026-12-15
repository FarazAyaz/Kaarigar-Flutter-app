import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_brand_mark.dart';
import '../widgets/inline_error_banner.dart';
import '../widgets/password_strength_meter.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    this.initialRole = UserRole.customer,
  });

  final UserRole initialRole;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late UserRole _selectedRole;
  bool _acceptedTerms = false;
  bool _termsError = false;
  bool _submittedOnce = false;
  String _passwordValue = '';

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole == UserRole.worker
        ? UserRole.worker
        : UserRole.customer;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _submittedOnce = true;
      _termsError = !_acceptedTerms;
    });

    final formValid = _formKey.currentState!.validate();
    if (!formValid || !_acceptedTerms) return;

    final auth = context.read<AuthProvider>();
    final ok = await auth.register(
      name: _nameController.text,
      email: _emailController.text,
      phone: _phoneController.text,
      password: _passwordController.text,
      role: _selectedRole,
    );

    if (!mounted) return;
    if (ok && auth.user != null) {
      showAppSnackBar(
        context,
        message: 'Account created! Welcome to Kaarigar, ${auth.user!.name}.',
        type: AppSnackBarType.success,
      );
    }
  }

  void _showTermsSheet() {
    showAppBottomSheet<void>(
      context,
      title: 'Terms & Privacy Policy',
      subtitle: 'Kaarigar — Islamabad & Rawalpindi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '• Customers agree to provide accurate service addresses and respectful conduct during bookings.\n'
            '• Workers must submit genuine CNIC and skill details for verification before displaying the Verified badge.\n'
            '• Reviews are permitted only once per completed booking by the booking customer.\n'
            '• Admin reserves the right to review complaints and suspend fraudulent accounts.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Accept & Close',
            onPressed: () {
              setState(() {
                _acceptedTerms = true;
                _termsError = false;
              });
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final auth = context.watch<AuthProvider>();

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          title: const Text('Create Account'),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                AppSpacing.sm,
                AppSpacing.screenPadding,
                AppSpacing.xl,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const AuthBrandMark(
                          size: 46,
                          enableGalleryShortcut: false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Join Kaarigar',
                                style: theme.textTheme.headlineLarge,
                              ),
                              Text(
                                'Create your ${_selectedRole.label.toLowerCase()} account in under a minute.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: semantic.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _RoleSegmentedToggle(
                      selectedRole: _selectedRole,
                      enabled: !auth.isLoading,
                      onChanged: (role) => setState(() => _selectedRole = role),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppCard(
                      borderRadius: 22,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Form(
                        key: _formKey,
                        autovalidateMode: _submittedOnce
                            ? AutovalidateMode.onUserInteraction
                            : AutovalidateMode.disabled,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InlineErrorBanner(
                              message: auth.errorMessage,
                              onDismiss: auth.clearError,
                            ),
                            AppTextField(
                              label: 'Full Name',
                              hint: 'e.g. Hamza Tariq',
                              controller: _nameController,
                              prefixIcon: Icons.person_outline_rounded,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['name'],
                              validator: AppValidators.fullName,
                              onChanged: (_) => auth.clearError(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: 'Email Address',
                              hint: 'name@example.com',
                              controller: _emailController,
                              prefixIcon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['email'],
                              validator: AppValidators.email,
                              onChanged: (_) => auth.clearError(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: 'Pakistani Mobile Number',
                              hint: '0300-1234567',
                              controller: _phoneController,
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['phone'],
                              validator: AppValidators.pakistanPhone,
                              onChanged: (_) => auth.clearError(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: 'Password',
                              hint: 'Min 8 characters with letters & numbers',
                              controller: _passwordController,
                              prefixIcon: Icons.lock_outline_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['password'],
                              validator: AppValidators.password,
                              onChanged: (value) {
                                auth.clearError();
                                setState(() => _passwordValue = value);
                              },
                            ),
                            PasswordStrengthMeter(password: _passwordValue),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: 'Confirm Password',
                              hint: 'Re-enter your password',
                              controller: _confirmPasswordController,
                              prefixIcon: Icons.lock_reset_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.done,
                              enabled: !auth.isLoading,
                              validator: (val) => AppValidators.confirmPassword(
                                val,
                                _passwordController.text,
                              ),
                              onFieldSubmitted: (_) {
                                if (!auth.isLoading) _submit();
                              },
                            ),
                            const SizedBox(height: AppSpacing.md),
                            InkWell(
                              onTap: auth.isLoading
                                  ? null
                                  : () => setState(() {
                                        _acceptedTerms = !_acceptedTerms;
                                        if (_acceptedTerms) _termsError = false;
                                      }),
                              borderRadius: AppSpacing.borderRadiusSm,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.xxs,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: Checkbox(
                                        value: _acceptedTerms,
                                        onChanged: auth.isLoading
                                            ? null
                                            : (val) => setState(() {
                                                  _acceptedTerms = val ?? false;
                                                  if (_acceptedTerms) {
                                                    _termsError = false;
                                                  }
                                                }),
                                        activeColor: colors.primary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(5),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Expanded(
                                      child: Wrap(
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            'I agree to the ',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          GestureDetector(
                                            onTap: _showTermsSheet,
                                            child: Text(
                                              'Terms & Privacy Policy',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colors.primary,
                                                fontWeight: FontWeight.w600,
                                                decoration:
                                                    TextDecoration.underline,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_termsError)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: AppSpacing.xs,
                                  top: AppSpacing.xxs,
                                ),
                                child: Text(
                                  'Please accept the Terms & Privacy Policy to continue',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.error,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.lg),
                            AppButton(
                              label: 'Create ${_selectedRole.label} Account',
                              icon: Icons.person_add_alt_1_rounded,
                              isLoading: auth.isLoading,
                              onPressed: auth.isLoading ? null : _submit,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Already have an account?',
                          style: theme.textTheme.bodyMedium,
                        ),
                        TextButton(
                          onPressed: auth.isLoading
                              ? null
                              : () {
                                  auth.clearError();
                                  Navigator.of(context)
                                      .pushReplacementNamed(AppRoutes.login);
                                },
                          child: Text(
                            'Sign In',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleSegmentedToggle extends StatelessWidget {
  const _RoleSegmentedToggle({
    required this.selectedRole,
    required this.enabled,
    required this.onChanged,
  });

  final UserRole selectedRole;
  final bool enabled;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: semantic.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: semantic.border),
      ),
      child: Row(
        children: [
          _buildSegment(
            context,
            role: UserRole.customer,
            label: 'Customer',
            icon: Icons.person_outline_rounded,
          ),
          _buildSegment(
            context,
            role: UserRole.worker,
            label: 'Worker',
            icon: Icons.engineering_outlined,
          ),
        ],
      ),
    );
  }

  Widget _buildSegment(
    BuildContext context, {
    required UserRole role,
    required String label,
    required IconData icon,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final selected = selectedRole == role;

    return Expanded(
      child: GestureDetector(
        onTap: enabled ? () => onChanged(role) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? colors.onPrimary : semantic.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: selected ? colors.onPrimary : semantic.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
