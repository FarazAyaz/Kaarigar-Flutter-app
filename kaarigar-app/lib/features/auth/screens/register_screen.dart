import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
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

    final navigator = Navigator.of(context);
    final isUrdu = context.readIsUrdu;
    final auth = context.read<AuthProvider>();
    final ok = await auth.register(
      name: _nameController.text,
      email: _emailController.text,
      phone: _phoneController.text,
      password: _passwordController.text,
      role: _selectedRole,
    );

    // Use the root Navigator context so the SnackBar renders cleanly over the
    // destination dashboard even after RegisterScreen is cleared from the stack.
    if (ok && auth.user != null && navigator.mounted) {
      showAppSnackBar(
        navigator.context,
        message: isUrdu
            ? 'اکاؤنٹ بن گیا! کاریگر میں خوش آمدید، ${auth.user!.name}۔'
            : 'Account created! Welcome to Kaarigar, ${auth.user!.name}.',
        type: AppSnackBarType.success,
      );
    }
  }

  void _showTermsSheet() {
    final isUrdu = context.readIsUrdu;
    showAppBottomSheet<void>(
      context,
      title: isUrdu ? 'شرائط اور رازداری کی پالیسی' : 'Terms & Privacy Policy',
      subtitle: isUrdu
          ? 'کاریگر — اسلام آباد اور راولپنڈی'
          : 'Kaarigar — Islamabad & Rawalpindi',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isUrdu
                ? '• صارفین درست پتہ درج کرنے اور بکنگ کے دوران شائستہ رویہ اختیار کرنے کے پابند ہیں۔\n'
                  '• کاریگروں کے لیے تصدیق شدہ بیج حاصل کرنے سے پہلے درست شناختی کارڈ اور مہارت کی تفصیل جمع کرانا ضروری ہے۔\n'
                  '• ہر مکمل بکنگ پر صرف متعلقہ صارف ہی ایک بار ریویو دے سکتا ہے۔\n'
                  '• ایڈمن شکایات کا جائزہ لینے اور جعلی یا خلاف ورزی کرنے والے اکاؤنٹس معطل کرنے کا حق رکھتا ہے۔'
                : '• Customers agree to provide accurate service addresses and respectful conduct during bookings.\n'
                  '• Workers must submit genuine CNIC and skill details for verification before displaying the Verified badge.\n'
                  '• Reviews are permitted only once per completed booking by the booking customer.\n'
                  '• Admin reserves the right to review complaints and suspend fraudulent accounts.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: isUrdu ? 'قبول کریں اور بند کریں' : 'Accept & Close',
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
          leading: const AppBackButton(fallbackRoute: AppRoutes.login),
          title: Text(context.tr('Create Account', 'اکاؤنٹ بنائیں')),
          actions: [
            Builder(
              builder: (ctx) {
                final loc = ctx.watch<LocaleProvider?>();
                if (loc == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: Center(
                    child: LanguageTogglePill(
                      isUrdu: loc.isUrdu,
                      onChanged: loc.setUrdu,
                    ),
                  ),
                );
              },
            ),
          ],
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
                                context.tr('Join Kaarigar', 'کاریگر میں شامل ہوں'),
                                style: theme.textTheme.headlineLarge,
                              ),
                              Text(
                                context.tr(
                                  'Create your ${_selectedRole.label.toLowerCase()} account in under a minute.',
                                  'ایک منٹ سے کم وقت میں اپنا ${_selectedRole.urduLabel} اکاؤنٹ بنائیں۔',
                                ),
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
                    if (auth.pendingBooking != null) ...[
                      Container(
                        key: const ValueKey('register_pending_booking_banner'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.tealSurface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: colors.primary.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.event_available_rounded,
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                auth.pendingBooking!.workerName != null
                                    ? context.tr(
                                        'Create a customer account to continue booking with ${auth.pendingBooking!.workerName}.',
                                        '${auth.pendingBooking!.workerName} کے ساتھ بکنگ جاری رکھنے کے لیے کسٹمر اکاؤنٹ بنائیں۔',
                                      )
                                    : context.tr(
                                        'Create an account to continue booking.',
                                        'بکنگ جاری رکھنے کے لیے اکاؤنٹ بنائیں۔',
                                      ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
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
                              label: context.tr('Full Name', 'پورا نام'),
                              hint: context.tr('e.g. Hamza Tariq', 'مثلاً حمزہ طارق'),
                              controller: _nameController,
                              prefixIcon: Icons.person_outline_rounded,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['name'],
                              validator: (v) => AppValidators.fullName(
                                v,
                                isUrdu: context.readIsUrdu,
                              ),
                              onChanged: (_) => auth.clearError(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: context.tr('Email Address', 'ای میل ایڈریس'),
                              hint: 'name@example.com',
                              controller: _emailController,
                              prefixIcon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['email'],
                              validator: (v) => AppValidators.email(
                                v,
                                isUrdu: context.readIsUrdu,
                              ),
                              onChanged: (_) => auth.clearError(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: context.tr(
                                'Pakistani Mobile Number',
                                'پاکستانی موبائل نمبر',
                              ),
                              hint: '0300-1234567',
                              controller: _phoneController,
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['phone'],
                              validator: (v) => AppValidators.pakistanPhone(
                                v,
                                isUrdu: context.readIsUrdu,
                              ),
                              onChanged: (_) => auth.clearError(),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: context.tr('Password', 'پاس ورڈ'),
                              hint: context.tr(
                                'Min 8 characters with letters & numbers',
                                'کم از کم 8 حروف بمع انگریزی حروف اور ہندسے',
                              ),
                              controller: _passwordController,
                              prefixIcon: Icons.lock_outline_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.next,
                              enabled: !auth.isLoading,
                              errorText: auth.fieldErrors['password'],
                              validator: (v) => AppValidators.password(
                                v,
                                isUrdu: context.readIsUrdu,
                              ),
                              onChanged: (value) {
                                auth.clearError();
                                setState(() => _passwordValue = value);
                              },
                            ),
                            PasswordStrengthMeter(password: _passwordValue),
                            const SizedBox(height: AppSpacing.md),
                            AppTextField(
                              label: context.tr('Confirm Password', 'پاس ورڈ کی تصدیق'),
                              hint: context.tr(
                                'Re-enter your password',
                                'پاس ورڈ دوبارہ درج کریں',
                              ),
                              controller: _confirmPasswordController,
                              prefixIcon: Icons.lock_reset_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.done,
                              enabled: !auth.isLoading,
                              validator: (val) => AppValidators.confirmPassword(
                                val,
                                _passwordController.text,
                                isUrdu: context.readIsUrdu,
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
                                            context.tr(
                                              'I agree to the ',
                                              'میں متفق ہوں ',
                                            ),
                                            style: theme.textTheme.bodySmall,
                                          ),
                                          GestureDetector(
                                            onTap: _showTermsSheet,
                                            child: Text(
                                              context.tr(
                                                'Terms & Privacy Policy',
                                                'شرائط اور رازداری کی پالیسی سے',
                                              ),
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
                                padding: const EdgeInsetsDirectional.only(
                                  start: AppSpacing.xs,
                                  top: AppSpacing.xxs,
                                ),
                                child: Text(
                                  context.tr(
                                    'Please accept the Terms & Privacy Policy to continue',
                                    'آگے بڑھنے کے لیے براہ کرم شرائط و ضوابط قبول کریں',
                                  ),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.error,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.lg),
                            AppButton(
                              label: context.tr(
                                'Create ${_selectedRole.label} Account',
                                '${_selectedRole.urduLabel} اکاؤنٹ بنائیں',
                              ),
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
                          context.tr(
                            'Already have an account?',
                            'پہلے سے اکاؤنٹ موجود ہے؟',
                          ),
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
                            context.tr('Sign In', 'سائن ان کریں'),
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
            label: UserRole.customer.localizedLabel(context.isUrduLocale),
            icon: Icons.person_outline_rounded,
          ),
          _buildSegment(
            context,
            role: UserRole.worker,
            label: UserRole.worker.localizedLabel(context.isUrduLocale),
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
