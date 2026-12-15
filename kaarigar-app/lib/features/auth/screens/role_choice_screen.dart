import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../widgets/auth_brand_mark.dart';

/// Commercial Role Selection screen with Customer & Worker cards,
/// EN | اردو toggle, bundled home-service hero art, and TTS Listen button.
class RoleChoiceScreen extends StatefulWidget {
  const RoleChoiceScreen({super.key});

  @override
  State<RoleChoiceScreen> createState() => _RoleChoiceScreenState();
}

class _RoleChoiceScreenState extends State<RoleChoiceScreen> {
  UserRole _selectedRole = UserRole.customer;

  void _continueToRegister() {
    Navigator.of(context).pushNamed(
      '${AppRoutes.register}?role=${_selectedRole.apiValue}',
      arguments: _selectedRole,
    );
  }

  void _speakIntro(LocaleProvider loc) {
    try {
      final voice = context.read<VoiceAgentProvider>();
      voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      voice.speakConfirmation(
        loc.isUrdu
            ? 'کاریگر میں خوش آمدید! آپ کاریگر ہیں یا گھر کے لیے کاریگر چاہیے؟ انتخاب کریں اور آگے بڑھیں۔'
            : 'Welcome to Kaarigar! Choose whether you need a home service or offer a trade service, then tap Continue.',
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const AuthBrandMark(size: 40),
                          const SizedBox(width: 10),
                          Text(
                            AppConstants.appName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      LanguageTogglePill(
                        isUrdu: loc.isUrdu,
                        onChanged: loc.setUrdu,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    loc.t('Choose Your Role', 'اپنا کردار منتخب کریں'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.displayMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    loc.t(
                      'How will you use Kaarigar?',
                      'آپ کاریگر کس طرح استعمال کریں گے؟',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: semantic.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _RoleChoiceCard(
                    title: loc.t('I need a worker at home', 'مجھے کاریگر چاہیے'),
                    badge: loc.t('Customer', 'کسٹمر'),
                    subtitle: loc.t(
                      'Find & book verified home-service experts',
                      'تصدیق شدہ ماہر تلاش اور بک کریں',
                    ),
                    icon: Icons.home_rounded,
                    iconBg: AppColors.primarySurfaceLight,
                    iconFg: AppColors.primary,
                    selected: _selectedRole == UserRole.customer,
                    onTap: () =>
                        setState(() => _selectedRole = UserRole.customer),
                  ),
                  const SizedBox(height: AppSpacing.sm + 4),
                  _RoleChoiceCard(
                    title: loc.t('I am a worker — I want jobs', 'میں کاریگر ہوں'),
                    badge: loc.t('Worker', 'کاریگر'),
                    subtitle: loc.t(
                      'Build your trade profile, get verified & earn',
                      'پروفائل بنائیں، تصدیق کروائیں اور کام حاصل کریں',
                    ),
                    icon: Icons.engineering_rounded,
                    iconBg: AppColors.accentSoftLight,
                    iconFg: AppColors.accentDark,
                    selected: _selectedRole == UserRole.worker,
                    onTap: () =>
                        setState(() => _selectedRole = UserRole.worker),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Compact visual banner matching the reference home-services showcase
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: 112,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            'assets/images/home_illustration.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: semantic.tealSurface,
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primaryDark.withValues(alpha: 0.72),
                                  AppColors.primary.withValues(alpha: 0.2),
                                ],
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                              ),
                            ),
                          ),
                          Positioned(
                            left: 14,
                            right: 14,
                            bottom: 12,
                            child: Text(
                              loc.t(
                                '6 Trades · Verified Pros · Islamabad & Rawalpindi',
                                '6 شعبے · تصدیق شدہ کاریگر · اسلام آباد اور راولپنڈی',
                              ),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      ListenButton(
                        compact: true,
                        isUrdu: loc.isUrdu,
                        onTap: () => _speakIntro(loc),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppButton(
                          label: _selectedRole == UserRole.customer
                              ? loc.t('Continue as Customer', 'کسٹمر کے طور پر جاری رکھیں')
                              : loc.t('Continue as Worker', 'کاریگر کے طور پر جاری رکھیں'),
                          trailingIcon: Icons.arrow_forward_rounded,
                          onPressed: _continueToRegister,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        loc.t('Already have an account?', 'پہلے سے اکاؤنٹ ہے؟'),
                        style: theme.textTheme.bodyMedium,
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context)
                            .pushReplacementNamed(AppRoutes.login),
                        child: Text(
                          loc.t('Sign In', 'سائن ان'),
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
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.title,
    required this.badge,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String badge;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected
            ? (isDark ? AppColors.primaryContainerDark : AppColors.primarySurfaceLight)
            : semantic.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? colors.primary : semantic.border,
          width: selected ? 2 : 1,
        ),
        boxShadow: AppSpacing.cardShadow(theme.brightness),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.primary
                        : (isDark ? iconFg.withValues(alpha: 0.2) : iconBg),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    icon,
                    size: 27,
                    color: selected ? colors.onPrimary : iconFg,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.primary.withValues(alpha: 0.14)
                              : semantic.surfaceSubtle,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                        child: Text(
                          badge,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: selected ? colors.primary : semantic.textSecondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: semantic.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? colors.primary : Colors.transparent,
                    border: Border.all(
                      color: selected ? colors.primary : semantic.border,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: colors.onPrimary,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
