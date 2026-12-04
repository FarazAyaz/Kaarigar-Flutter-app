import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../providers/auth_provider.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.icon,
    required this.badgeIcon,
    required this.badgeLabel,
    required this.title,
    required this.description,
    required this.accentColor,
  });

  final IconData icon;
  final IconData badgeIcon;
  final String badgeLabel;
  final String title;
  final String description;
  final Color accentColor;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _slides = [
    _OnboardingSlideData(
      icon: Icons.verified_user_rounded,
      badgeIcon: Icons.check_circle_rounded,
      badgeLabel: 'CNIC & Skill Checked',
      title: 'Verified Home Experts',
      description:
          'Find trusted electricians, plumbers, carpenters, and painters across Islamabad and Rawalpindi — verified by our admin team.',
      accentColor: AppColors.primary,
    ),
    _OnboardingSlideData(
      icon: Icons.calendar_month_rounded,
      badgeIcon: Icons.bolt_rounded,
      badgeLabel: 'Clear PKR Rates',
      title: 'Book in Minutes',
      description:
          'Compare upfront starting rates, pick a date and area like G-10, F-8, Saddar, or Bahria Town, and track every booking step.',
      accentColor: AppColors.accent,
    ),
    _OnboardingSlideData(
      icon: Icons.star_rounded,
      badgeIcon: Icons.support_agent_rounded,
      badgeLabel: 'Protected Bookings',
      title: 'Real Reviews & Support',
      description:
          'Only completed jobs can be rated — keeping reviews authentic, backed by dedicated admin complaint resolution.',
      accentColor: AppColors.success,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await context.read<AuthProvider>().completeOnboarding();
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.roleChoice);
  }

  void _nextSlide() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenPadding,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kaarigar',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  TextButton(
                    onPressed: _finishOnboarding,
                    child: Text(
                      'Skip',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenPadding,
                      vertical: AppSpacing.md,
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: AppSpacing.md),
                        _SlideIllustration(slide: slide),
                        const SizedBox(height: AppSpacing.xl),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xxs + 2,
                          ),
                          decoration: BoxDecoration(
                            color: slide.accentColor.withValues(alpha: 0.12),
                            borderRadius: AppSpacing.borderRadiusPill,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                slide.badgeIcon,
                                size: 15,
                                color: slide.accentColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                slide.badgeLabel,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: slide.accentColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.displayMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340),
                          child: Text(
                            slide.description,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: semantic.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                AppSpacing.sm,
                AppSpacing.screenPadding,
                AppSpacing.lg,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_slides.length, (index) {
                      final active = index == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 28 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active ? colors.primary : semantic.border,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: isLast ? 'Get Started' : 'Continue',
                    icon: isLast
                        ? Icons.arrow_forward_rounded
                        : Icons.chevron_right_rounded,
                    onPressed: _nextSlide,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideIllustration extends StatelessWidget {
  const _SlideIllustration({required this.slide});

  final _OnboardingSlideData slide;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    return Container(
      width: 220,
      height: 220,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: slide.accentColor.withValues(alpha: 0.08),
        border: Border.all(
          color: slide.accentColor.withValues(alpha: 0.18),
          width: 1.5,
        ),
      ),
      child: Center(
        child: Container(
          width: 146,
          height: 146,
          decoration: BoxDecoration(
            color: semantic.surfaceElevated,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: semantic.border),
            boxShadow: AppSpacing.cardShadow(Theme.of(context).brightness),
          ),
          child: Icon(
            slide.icon,
            size: 68,
            color: slide.accentColor,
          ),
        ),
      ),
    );
  }
}
