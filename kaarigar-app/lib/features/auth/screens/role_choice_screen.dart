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

/// W1-style Welcome & Role Choice screen with EN | اردو toggle, 4 trade showcase,
/// selectable Customer / Worker cards, and TTS Listen button.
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
                  // Top row: Brand mark + EN | اردو pill (exact W1 header)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const AuthBrandMark(size: 40),
                          const SizedBox(width: AppSpacing.xs + 2),
                          Text(
                            AppConstants.appName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: semantic.textPrimary,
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
                  const SizedBox(height: AppSpacing.md),
                  // W1 Lavender 4-Trade Showcase Card
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: semantic.lavenderSurface,
                      borderRadius: AppSpacing.borderRadiusLg,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: ServiceCategory.values.map((cat) {
                            return Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: semantic.surfaceElevated,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                cat.icon,
                                size: 26,
                                color: cat.tileFg,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          loc.t(
                            'Electrician · Plumber · Carpenter · Painter',
                            'الیکٹریشن · پلمبر · کارپینٹر · پینٹر',
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: semantic.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    loc.t('Welcome!', 'خوش آمدید!'),
                    style: theme.textTheme.displayMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    loc.t(
                      'How will you use Kaarigar?',
                      'آپ کون ہیں؟ اپنا اکاؤنٹ منتخب کریں',
                    ),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: semantic.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _W1RoleTile(
                    title: loc.t('I need a worker at home', 'مجھے کاریگر چاہیے'),
                    subtitle: loc.t(
                      'Customer · Find & book verified experts',
                      'کسٹمر · تصدیق شدہ ماہر بک کریں',
                    ),
                    icon: Icons.home_outlined,
                    iconBg: AppColors.plumberBg,
                    iconFg: AppColors.plumberFg,
                    selected: _selectedRole == UserRole.customer,
                    onTap: () =>
                        setState(() => _selectedRole = UserRole.customer),
                  ),
                  const SizedBox(height: AppSpacing.sm + 2),
                  _W1RoleTile(
                    title: loc.t('I am a worker — I want jobs', 'میں کاریگر ہوں'),
                    subtitle: loc.t(
                      'Worker · Build profile & get verified',
                      'کاریگر · پروفائل بنائیں اور کام حاصل کریں',
                    ),
                    icon: Icons.carpenter_outlined,
                    iconBg: AppColors.carpenterBg,
                    iconFg: AppColors.carpenterFg,
                    selected: _selectedRole == UserRole.worker,
                    onTap: () =>
                        setState(() => _selectedRole = UserRole.worker),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Bottom row: Listen TTS button + Full-width Navy Continue button (exact W1)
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
                              ? loc.t('Continue as Customer', 'آگے بڑھیں')
                              : loc.t('Continue as Worker', 'آگے بڑھیں'),
                          icon: Icons.arrow_forward_rounded,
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

class _W1RoleTile extends StatelessWidget {
  const _W1RoleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.selected,
    required this.onTap,
  });

  final String title;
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

    return Material(
      color: selected ? semantic.lavenderSurface : semantic.surfaceElevated,
      borderRadius: AppSpacing.borderRadiusLg,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.borderRadiusLg,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppSpacing.borderRadiusLg,
            border: Border.all(
              color: selected ? colors.primary : semantic.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? colors.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? colors.primary : semantic.border,
                    width: 1.8,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check_rounded, size: 16, color: colors.onPrimary)
                    : null,
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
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
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 24, color: iconFg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
