import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_brand_mark.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.assetPath,
    required this.fallbackIcon,
    required this.badgeIcon,
    required this.badgeLabel,
    required this.title,
    required this.description,
    required this.accentColor,
  });

  final String assetPath;
  final IconData fallbackIcon;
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
      assetPath: 'assets/images/onboarding_hero.jpg',
      fallbackIcon: Icons.verified_user_rounded,
      badgeIcon: Icons.verified_rounded,
      badgeLabel: 'CNIC & Skill Checked',
      title: 'Verified Home Experts',
      description:
          'Find trusted electricians, plumbers, AC technicians, carpenters, mechanics, and painters across Islamabad and Rawalpindi.',
      accentColor: AppColors.primary,
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/home_illustration.jpg',
      fallbackIcon: Icons.calendar_month_rounded,
      badgeIcon: Icons.bolt_rounded,
      badgeLabel: 'Clear PKR Rates',
      title: 'Book in Minutes',
      description:
          'Compare upfront starting rates, pick your Islamabad or Rawalpindi area, and track every step from arrival to completion.',
      accentColor: AppColors.accentDark,
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/ai_assistant_banner.jpg',
      fallbackIcon: Icons.auto_awesome_rounded,
      badgeIcon: Icons.support_agent_rounded,
      badgeLabel: 'AI Diagnosis & Protected Reviews',
      title: 'Real Reviews & Support',
      description:
          'Describe or snap a photo for fair PKR estimates, and read authentic ratings from verified completed bookings.',
      accentColor: AppColors.successDark,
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
                  Row(
                    children: [
                      const AuthBrandMark(
                        size: 36,
                        enableGalleryShortcut: false,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Kaarigar',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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
                      vertical: AppSpacing.sm,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        children: [
                          _HeroIllustrationCard(slide: slide),
                          const SizedBox(height: AppSpacing.lg),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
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
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.textSecondary,
                                height: 1.55,
                              ),
                            ),
                          ),
                        ],
                      ),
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
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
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
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: _nextSlide,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroIllustrationCard extends StatelessWidget {
  const _HeroIllustrationCard({required this.slide});

  final _OnboardingSlideData slide;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;

    return Container(
      height: 240,
      width: double.infinity,
      decoration: BoxDecoration(
        color: semantic.surfaceElevated,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: semantic.border),
        boxShadow: AppSpacing.cardShadow(Theme.of(context).brightness),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        slide.assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          color: slide.accentColor.withValues(alpha: 0.08),
          child: Center(
            child: Icon(
              slide.fallbackIcon,
              size: 72,
              color: slide.accentColor,
            ),
          ),
        ),
      ),
    );
  }
}
