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

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submittedOnce = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _submittedOnce = true);

    if (!_formKey.currentState!.validate()) return;

    final navigator = Navigator.of(context);
    final isUrdu = context.readIsUrdu;
    final auth = context.read<AuthProvider>();
    final ok = await auth.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    // Show the welcome SnackBar on the root Navigator context so it renders
    // cleanly over the destination dashboard even after LoginScreen is removed.
    if (ok && auth.user != null && navigator.mounted) {
      showAppSnackBar(
        navigator.context,
        message: isUrdu
            ? 'خوش آمدید، ${auth.user!.name}!'
            : 'Welcome back, ${auth.user!.name}!',
        type: AppSnackBarType.success,
      );
    }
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
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    return Opacity(
                      opacity: value,
                      child: Transform.translate(
                        offset: Offset(0, 14 * (1 - value)),
                        child: child,
                      ),
                    );
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Builder(
                        builder: (ctx) {
                          final loc = ctx.watch<LocaleProvider?>();
                          final canPop = Navigator.of(ctx).canPop();
                          if (loc == null && !canPop) {
                            return const SizedBox.shrink();
                          }
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (canPop)
                                const AppBackButton(
                                  fallbackRoute: AppRoutes.customerHome,
                                )
                              else
                                const SizedBox.shrink(),
                              if (loc != null)
                                LanguageTogglePill(
                                  isUrdu: loc.isUrdu,
                                  onChanged: loc.setUrdu,
                                ),
                            ],
                          );
                        },
                      ),
                      const Center(child: AuthBrandMark(size: 64)),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        context.tr(AppConstants.appName, 'کاریگر'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        context.tr('Welcome back', 'خوش آمدید'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.displayMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        context.tr(
                          'Sign in to your Kaarigar account to book or manage jobs.',
                          'بکنگ کرنے یا کام سنبھالنے کے لیے اپنے کاریگر اکاؤنٹ میں سائن ان کریں۔',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: semantic.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (auth.pendingBooking != null) ...[
                        Container(
                          key: const ValueKey('login_pending_booking_banner'),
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
                                          'Sign in to continue booking with ${auth.pendingBooking!.workerName}.',
                                          '${auth.pendingBooking!.workerName} کے ساتھ بکنگ جاری رکھنے کے لیے سائن ان کریں۔',
                                        )
                                      : context.tr(
                                          'Sign in to continue booking.',
                                          'بکنگ جاری رکھنے کے لیے سائن ان کریں۔',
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
                                label: context.tr('Password', 'پاس ورڈ'),
                                hint: context.tr(
                                  'Enter your password',
                                  'اپنا پاس ورڈ درج کریں',
                                ),
                                controller: _passwordController,
                                prefixIcon: Icons.lock_outline_rounded,
                                isPassword: true,
                                textInputAction: TextInputAction.done,
                                enabled: !auth.isLoading,
                                errorText: auth.fieldErrors['password'],
                                validator: (v) => AppValidators.loginPassword(
                                  v,
                                  isUrdu: context.readIsUrdu,
                                ),
                                onChanged: (_) => auth.clearError(),
                                onFieldSubmitted: (_) {
                                  if (!auth.isLoading) _submit();
                                },
                              ),
                              const SizedBox(height: 6),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: TextButton(
                                  onPressed: auth.isLoading
                                      ? null
                                      : () {
                                          auth.clearError();
                                          Navigator.of(context).pushNamed(
                                            AppRoutes.forgotPassword,
                                          );
                                        },
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    context.tr(
                                      'Forgot password?',
                                      'پاس ورڈ بھول گئے؟',
                                    ),
                                    style:
                                        theme.textTheme.labelMedium?.copyWith(
                                      color: colors.primary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              AppButton(
                                label: context.tr('Sign In', 'سائن ان کریں'),
                                icon: Icons.login_rounded,
                                isLoading: auth.isLoading,
                                onPressed: auth.isLoading ? null : _submit,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Center(
                                child: TextButton.icon(
                                  key: const ValueKey(
                                    'login_server_diagnostics_btn',
                                  ),
                                  onPressed: auth.isLoading
                                      ? null
                                      : () => Navigator.of(context).pushNamed(
                                            AppRoutes.serverDiagnostics,
                                          ),
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  icon: Icon(
                                    Icons.monitor_heart_outlined,
                                    size: 16,
                                    color: colors.primary,
                                  ),
                                  label: Text(
                                    context.tr(
                                      'Server Diagnostics',
                                      'سرور کنکشن چیک کریں',
                                    ),
                                    style:
                                        theme.textTheme.labelMedium?.copyWith(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            context.tr('New to Kaarigar?', 'کاریگر پر نئے ہیں؟'),
                            style: theme.textTheme.bodyMedium,
                          ),
                          TextButton(
                            onPressed: auth.isLoading
                                ? null
                                : () {
                                    auth.clearError();
                                    Navigator.of(context)
                                        .pushNamed(AppRoutes.roleChoice);
                                  },
                            child: Text(
                              context.tr('Create Account', 'اکاؤنٹ بنائیں'),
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
      ),
    );
  }
}
