import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_state.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_brand_mark.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _scaleAnimation = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final semantic = context.semanticColors;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: auth.isOfflineRestoreFailure
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ErrorState(
                          isOffline: true,
                          message: auth.errorMessage ??
                              'Could not verify your saved session because the server is offline.',
                          onRetry: () => auth.restoreSession(),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        AppButton(
                          label: 'Sign in with another account',
                          variant: AppButtonVariant.outline,
                          size: AppButtonSize.medium,
                          onPressed: () => auth.resetToLogin(),
                        ),
                      ],
                    )
                  : FadeTransition(
                      opacity: _fadeAnimation,
                      child: ScaleTransition(
                        scale: _scaleAnimation,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const AuthBrandMark(
                              size: 88,
                              enableGalleryShortcut: false,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              AppConstants.appName,
                              style: theme.textTheme.displayLarge,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              AppConstants.tagline,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            SizedBox(
                              width: 140,
                              child: ClipRRect(
                                borderRadius: AppSpacing.borderRadiusPill,
                                child: LinearProgressIndicator(
                                  minHeight: 4,
                                  backgroundColor: semantic.border,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    theme.colorScheme.primary,
                                  ),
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
