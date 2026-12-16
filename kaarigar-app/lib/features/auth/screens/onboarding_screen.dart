import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/language_toggle_pill.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_brand_mark.dart';

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.assetPath,
    required this.fallbackIcon,
    required this.badgeIcon,
    required this.badgeLabelEn,
    required this.badgeLabelUr,
    required this.titleEn,
    required this.titleUr,
    required this.descriptionEn,
    required this.descriptionUr,
    required this.accentColor,
  });

  final String assetPath;
  final IconData fallbackIcon;
  final IconData badgeIcon;
  final String badgeLabelEn;
  final String badgeLabelUr;
  final String titleEn;
  final String titleUr;
  final String descriptionEn;
  final String descriptionUr;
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
      badgeLabelEn: 'CNIC & Skill Checked',
      badgeLabelUr: 'شناختی کارڈ اور مہارت کی جانچ',
      titleEn: 'Verified Home Experts',
      titleUr: 'تصدیق شدہ گھریلو ماہرین',
      descriptionEn:
          'Find trusted electricians, plumbers, AC technicians, carpenters, mechanics, and painters across Islamabad and Rawalpindi.',
      descriptionUr:
          'اسلام آباد اور راولپنڈی میں قابل اعتماد الیکٹریشن، پلمبر، اے سی ٹیکنیشن، کارپینٹر، مکینک اور پینٹر آسانی سے تلاش کریں۔',
      accentColor: AppColors.primary,
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/home_illustration.jpg',
      fallbackIcon: Icons.calendar_month_rounded,
      badgeIcon: Icons.bolt_rounded,
      badgeLabelEn: 'Clear PKR Rates',
      badgeLabelUr: 'واضح اور مناسب نرخ',
      titleEn: 'Book in Minutes',
      titleUr: 'منٹوں میں بکنگ کریں',
      descriptionEn:
          'Compare upfront starting rates, pick your Islamabad or Rawalpindi area, and track every step from arrival to completion.',
      descriptionUr:
          'ابتدائی نرخ کا موازنہ کریں، اسلام آباد یا راولپنڈی کا علاقہ منتخب کریں، اور آمد سے تکمیل تک ہر مرحلہ دیکھیں۔',
      accentColor: AppColors.accentDark,
    ),
    _OnboardingSlideData(
      assetPath: 'assets/images/ai_assistant_banner.jpg',
      fallbackIcon: Icons.auto_awesome_rounded,
      badgeIcon: Icons.support_agent_rounded,
      badgeLabelEn: 'AI Diagnosis & Protected Reviews',
      badgeLabelUr: 'ذہین تشخیص اور مستند آراء',
      titleEn: 'Real Reviews & Support',
      titleUr: 'حقیقی آراء اور مکمل رہنمائی',
      descriptionEn:
          'Describe or snap a photo for fair PKR estimates, and read authentic ratings from verified completed bookings.',
      descriptionUr:
          'مسئلہ لکھیں یا تصویر اپ لوڈ کریں، مناسب قیمت کا اندازہ حاصل کریں اور مکمل کاموں کی حقیقی آراء پڑھیں۔',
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
                        context.tr('Kaarigar', 'کاریگر'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (ctx) {
                          final loc = ctx.watch<LocaleProvider?>();
                          if (loc == null) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: LanguageTogglePill(
                              isUrdu: loc.isUrdu,
                              onChanged: loc.setUrdu,
                            ),
                          );
                        },
                      ),
                      TextButton(
                        onPressed: _finishOnboarding,
                        child: Text(
                          context.tr('Skip', 'چھوڑیں'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: semantic.textSecondary,
                          ),
                        ),
                      ),
                    ],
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
                                  context.tr(
                                    slide.badgeLabelEn,
                                    slide.badgeLabelUr,
                                  ),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: slide.accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            context.tr(slide.titleEn, slide.titleUr),
                            textAlign: TextAlign.center,
                            style: theme.textTheme.displayMedium,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 340),
                            child: Text(
                              context.tr(
                                slide.descriptionEn,
                                slide.descriptionUr,
                              ),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: semantic.textSecondary,
                                height: context.isUrduLocale ? 1.85 : 1.55,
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
                      label: isLast
                          ? context.tr('Get Started', 'شروع کریں')
                          : context.tr('Continue', 'آگے بڑھیں'),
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
