import 'package:flutter/material.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';

/// UI-only Forgot Password screen matching the clean Deep Teal Reset Password design.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _submitted = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitted = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: const AppBackButton(fallbackRoute: AppRoutes.login),
          title: Text(context.tr('Reset Password', 'پاس ورڈ ری سیٹ کریں')),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: _submitted
                      ? AppCard(
                          key: const ValueKey('sent'),
                          borderRadius: 22,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            children: [
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: semantic.successSurface,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.mark_email_read_rounded,
                                  size: 36,
                                  color: semantic.success,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                context.tr(
                                  'Reset Request Noted',
                                  'ری سیٹ درخواست موصول ہو گئی',
                                ),
                                style: theme.textTheme.headlineSmall,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                context.tr(
                                  'Password recovery emails for ${_emailController.text.trim()} will be enabled once email delivery is connected in an upcoming release.',
                                  '${_emailController.text.trim()} کے لیے پاس ورڈ بحالی کی ای میل آئندہ اپ ڈیٹ میں ای میل سروس منسلک ہونے پر فعال ہو جائے گی۔',
                                ),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: semantic.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              AppButton(
                                label: context.tr('Back to Sign In', 'سائن ان پر واپس جائیں'),
                                icon: Icons.arrow_back_rounded,
                                onPressed: () => Navigator.of(context)
                                    .pushReplacementNamed(AppRoutes.login),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          key: const ValueKey('form'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 78,
                                    height: 78,
                                    decoration: BoxDecoration(
                                      color: semantic.tealSurface,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: colors.primary
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.mark_email_unread_rounded,
                                      color: colors.primary,
                                      size: 38,
                                    ),
                                  ),
                                  Positioned(
                                    right: -2,
                                    bottom: -2,
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: AppColors.accent,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: semantic.surfaceElevated,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.lock_reset_rounded,
                                        size: 16,
                                        color: AppColors.slate900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              context.tr(
                                'Forgot your password?',
                                'پاس ورڈ بھول گئے؟',
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              context.tr(
                                'Enter the email linked to your Kaarigar account and we will prepare recovery instructions.',
                                'اپنے کاریگر اکاؤنٹ سے منسلک ای میل درج کریں، ہم پاس ورڈ بحالی کی ہدایات تیار کر دیں گے۔',
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            AppCard(
                              borderRadius: 22,
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AppTextField(
                                      label: context.tr('Email Address', 'ای میل ایڈریس'),
                                      hint: 'name@example.com',
                                      controller: _emailController,
                                      prefixIcon: Icons.mail_outline_rounded,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.done,
                                      validator: (v) => AppValidators.email(
                                        v,
                                        isUrdu: context.readIsUrdu,
                                      ),
                                      onFieldSubmitted: (_) => _handleSubmit(),
                                    ),
                                    const SizedBox(height: AppSpacing.lg),
                                    AppButton(
                                      label: context.tr('Send Reset Link', 'ری سیٹ لنک بھیجیں'),
                                      icon: Icons.send_rounded,
                                      onPressed: _handleSubmit,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextButton.icon(
                              onPressed: () => Navigator.of(context)
                                  .pushReplacementNamed(AppRoutes.login),
                              icon: const Icon(Icons.arrow_back_rounded, size: 18),
                              label: Text(
                                context.tr(
                                  'Remembered your password? Sign In',
                                  'پاس ورڈ یاد آ گیا؟ سائن ان کریں',
                                ),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
