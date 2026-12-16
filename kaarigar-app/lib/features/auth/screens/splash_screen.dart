import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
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
    _scaleAnimation = Tween<double>(begin: 0.82, end: 1.0).animate(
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

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primary,
              AppColors.primaryDark,
              AppColors.primaryDeeper,
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle Islamabad Faisal Mosque & Margalla skyline silhouette at bottom
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 220,
              child: IgnorePointer(
                child: ShaderMask(
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.white],
                    stops: [0.0, 0.45],
                  ).createShader(bounds),
                  blendMode: BlendMode.dstIn,
                  child: Opacity(
                    opacity: 0.42,
                    child: Image.asset(
                      'assets/images/splash_skyline.jpg',
                      fit: BoxFit.cover,
                      alignment: Alignment.bottomCenter,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.screenPadding),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: auth.isOfflineRestoreFailure
                        ? AppCard(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ErrorState(
                                  isOffline: true,
                                  message: auth.errorMessage ??
                                      context.tr(
                                        'Could not verify your saved session because the server is offline.',
                                        'سرور آف لائن ہونے کی وجہ سے آپ کا محفوظ سیشن چیک نہیں ہو سکا۔',
                                      ),
                                  onRetry: () => auth.restoreSession(),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                AppButton(
                                  label: context.tr(
                                    'Sign in with another account',
                                    'دوسرے اکاؤنٹ سے سائن ان کریں',
                                  ),
                                  variant: AppButtonVariant.outline,
                                  size: AppButtonSize.medium,
                                  onPressed: () => auth.resetToLogin(),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                TextButton.icon(
                                  onPressed: () => Navigator.of(context)
                                      .pushNamed(AppRoutes.serverDiagnostics),
                                  icon: const Icon(
                                    Icons.monitor_heart_outlined,
                                    size: 18,
                                  ),
                                  label: Text(
                                    context.tr(
                                      'Server Connection Diagnostics',
                                      'سرور کنکشن چیک کریں',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : FadeTransition(
                            opacity: _fadeAnimation,
                            child: ScaleTransition(
                              scale: _scaleAnimation,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const AuthBrandMark(
                                    size: 92,
                                    enableGalleryShortcut: false,
                                    onDarkBackground: true,
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  Text(
                                    AppConstants.appName,
                                    style: theme.textTheme.displayLarge?.copyWith(
                                      color: Colors.white,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    context.tr(
                                      'Apka Ghar, Hamara Kaarigar',
                                      'آپ کا گھر، ہمارا کاریگر',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleMedium?.copyWith(
                                      color: AppColors.accent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppConstants.localizedTagline(
                                      context.isUrduLocale,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.white.withValues(alpha: 0.78),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xl),
                                  SizedBox(
                                    width: 148,
                                    child: ClipRRect(
                                      borderRadius: AppSpacing.borderRadiusPill,
                                      child: LinearProgressIndicator(
                                        minHeight: 4.5,
                                        backgroundColor:
                                            Colors.white.withValues(alpha: 0.2),
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                          AppColors.accent,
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
          ],
        ),
      ),
    );
  }
}
