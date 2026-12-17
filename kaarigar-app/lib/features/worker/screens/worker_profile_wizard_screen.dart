import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../providers/worker_provider.dart';
import '../widgets/skills_selector.dart';

/// Multi-step onboarding wizard for workers setting up their trade profile.
class WorkerProfileWizardScreen extends StatefulWidget {
  const WorkerProfileWizardScreen({super.key});

  @override
  State<WorkerProfileWizardScreen> createState() =>
      _WorkerProfileWizardScreenState();
}

class _WorkerProfileWizardScreenState extends State<WorkerProfileWizardScreen> {
  static const int _totalSteps = 3;

  int _step = 0;
  ServiceCategory _category = ServiceCategory.electrician;
  String _area = AppConstants.serviceAreas.first;
  List<String> _skills = [];
  String? _skillsError;

  final _step2FormKey = GlobalKey<FormState>();
  final _rateController = TextEditingController(text: '1500');
  final _customAreaController = TextEditingController();
  final _bioController = TextEditingController();

  @override
  void dispose() {
    _rateController.dispose();
    _customAreaController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  String get _effectiveArea {
    final custom = _customAreaController.text.trim();
    return custom.isNotEmpty ? custom : _area;
  }

  int get _parsedRate => int.tryParse(_rateController.text.trim()) ?? 0;

  void _nextStep() {
    FocusScope.of(context).unfocus();

    if (_step == 1) {
      final formOk = _step2FormKey.currentState?.validate() ?? false;
      if (_skills.isEmpty) {
        setState(
          () => _skillsError = context.trRead(
            'Please select or add at least one skill',
            'براہ کرم کم از کم ایک مہارت منتخب یا شامل کریں',
          ),
        );
        return;
      }
      setState(() => _skillsError = null);
      if (!formOk) return;
    }

    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    } else {
      _submitProfile();
    }
  }

  void _previousStep() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      final nav = Navigator.of(context);
      if (nav.canPop()) {
        nav.pop();
      } else {
        nav.pushNamedAndRemoveUntil(AppRoutes.workerHome, (_) => false);
      }
    }
  }

  Future<void> _submitProfile() async {
    final workerProvider = context.read<WorkerProvider>();
    final ok = await workerProvider.saveProfile(
      category: _category,
      skills: _skills,
      rate: _parsedRate,
      area: _effectiveArea,
      bio: _bioController.text.trim(),
    );

    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        message: context.trRead(
          'Worker profile saved! Apply for verification to earn your badge.',
          'پروفائل محفوظ ہو گئی! تصدیق شدہ بیج حاصل کرنے کے لیے درخواست دیں۔',
        ),
        type: AppSnackBarType.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final workerProvider = context.watch<WorkerProvider>();
    final userName = context.watch<AuthProvider>().user?.name ??
        (isUrdu ? 'آپ کا نام' : 'Your Name');
    final progress = (_step + 1) / _totalSteps;

    final stepTitles = isUrdu
        ? [
            'پیشہ اور سروس علاقہ',
            'مہارتیں اور ابتدائی نرخ',
            'تعارف اور پروفائل پیش نظارہ',
          ]
        : [
            'Trade & Service Area',
            'Skills & Starting Rate',
            'Bio & Profile Preview',
          ];

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          title: Text(isUrdu ? 'کاریگر پروفائل سیٹ اپ' : 'Worker Profile Setup'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: workerProvider.isSavingProfile ? null : _previousStep,
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.xs,
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isUrdu
                                ? 'مرحلہ ${_step + 1} از $_totalSteps · ${stepTitles[_step]}'
                                : 'Step ${_step + 1} of $_totalSteps · ${stepTitles[_step]}',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '${(progress * 100).round()}%',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: semantic.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ClipRRect(
                      borderRadius: AppSpacing.borderRadiusPill,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: progress),
                        duration: const Duration(milliseconds: 260),
                        builder: (_, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 7,
                          backgroundColor: semantic.border,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            colors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    AppSpacing.xs,
                    AppSpacing.screenPadding,
                    AppSpacing.lg,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InlineErrorBanner(
                        message: workerProvider.actionError,
                        onDismiss: workerProvider.clearActionError,
                      ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: switch (_step) {
                          0 => _buildStep1(context),
                          1 => _buildStep2(context),
                          _ => _buildStep3(context, userName),
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  AppSpacing.sm,
                  AppSpacing.screenPadding,
                  AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: semantic.surfaceElevated,
                  border: Border(top: BorderSide(color: semantic.border)),
                ),
                child: Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        child: AppButton(
                          label: isUrdu ? 'واپس' : 'Back',
                          variant: AppButtonVariant.outline,
                          onPressed: workerProvider.isSavingProfile
                              ? null
                              : _previousStep,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: _step == _totalSteps - 1
                            ? (isUrdu ? 'پروفائل محفوظ کریں' : 'Save Profile')
                            : (isUrdu ? 'آگے بڑھیں' : 'Continue'),
                        icon: _step == _totalSteps - 1
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        isLoading: workerProvider.isSavingProfile,
                        onPressed:
                            workerProvider.isSavingProfile ? null : _nextStep,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    return Column(
      key: const ValueKey('step-1'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: isUrdu ? 'اپنا پیشہ منتخب کریں' : 'Choose Your Trade',
          subtitle: isUrdu
              ? 'اپنی بنیادی سروس کی قسم منتخب کریں'
              : 'Select the primary service category you offer',
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: ServiceCategory.values.map((cat) {
            return CategoryChip(
              label: cat.localizedLabel(isUrdu),
              icon: cat.icon,
              selected: _category == cat,
              onTap: () {
                if (_category != cat) {
                  setState(() {
                    _category = cat;
                    _skills = [];
                  });
                }
              },
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: isUrdu ? 'بنیادی سروس علاقہ' : 'Primary Service Area',
          subtitle: isUrdu
              ? 'اسلام آباد یا راولپنڈی کا وہ علاقہ جہاں آپ کام کرتے ہیں'
              : 'Islamabad & Rawalpindi neighborhood you serve',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: AppConstants.serviceAreas.map((area) {
                  final selected =
                      _customAreaController.text.trim().isEmpty && _area == area;
                  return ChoiceChip(
                    label: Text(area),
                    selected: selected,
                    onSelected: (_) {
                      setState(() {
                        _area = area;
                        _customAreaController.clear();
                      });
                    },
                    selectedColor: colors.primaryContainer,
                    side: BorderSide(
                      color: selected ? colors.primary : semantic.border,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                label: isUrdu
                    ? 'یا کوئی دوسرا سیکٹر / علاقہ لکھیں'
                    : 'Or enter another sector / area',
                hint: 'e.g. I-8, E-11, Chaklala Scheme III',
                controller: _customAreaController,
                prefixIcon: Icons.location_on_outlined,
                onChanged: (_) => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2(BuildContext context) {
    final isUrdu = context.isUrduLocale;
    return Form(
      key: _step2FormKey,
      child: Column(
        key: const ValueKey('step-2'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: isUrdu ? 'آپ کی مہارتیں' : 'Your Skills',
            subtitle: isUrdu
                ? 'وہ کام منتخب کریں جن کے لیے صارفین آپ کو بک کر سکیں'
                : 'Pick services customers can hire you for',
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: SkillsSelector(
              category: _category,
              selectedSkills: _skills,
              errorText: _skillsError,
              onChanged: (next) => setState(() {
                _skills = next;
                if (next.isNotEmpty) _skillsError = null;
              }),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(
            title: isUrdu ? 'ابتدائی نرخ (PKR)' : 'Starting Rate (PKR)',
            subtitle: isUrdu
                ? 'معائنہ یا وزٹ کی ابتدائی فیس'
                : 'Upfront starting visit or inspection fee',
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: AppTextField(
              label: isUrdu ? 'ابتدائی نرخ (روپے)' : 'Starting Rate (Rs.)',
              hint: 'e.g. 1500',
              controller: _rateController,
              prefixIcon: Icons.payments_outlined,
              keyboardType: TextInputType.number,
              validator: (val) {
                final numVal = int.tryParse(val?.trim() ?? '');
                if (numVal == null) {
                  return context.trRead(
                    'Enter a valid whole number in PKR',
                    'PKR میں درست مکمل عدد درج کریں',
                  );
                }
                if (numVal < 200) {
                  return context.trRead(
                    'Minimum rate is Rs. 200',
                    'کم از کم نرخ 200 روپے ہے',
                  );
                }
                if (numVal > 100000) {
                  return context.trRead(
                    'Maximum rate is Rs. 100,000',
                    'زیادہ سے زیادہ نرخ 100,000 روپے ہے',
                  );
                }
                return null;
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3(BuildContext context, String userName) {
    final isUrdu = context.isUrduLocale;
    return Column(
      key: const ValueKey('step-3'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: isUrdu ? 'مختصر پیشہ ورانہ تعارف' : 'Short Professional Bio',
          subtitle: isUrdu
              ? 'اپنے تجربے اور کام کی خوبیوں کا ذکر کریں'
              : 'Highlight your experience and reliability',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: AppTextField(
            label: isUrdu ? 'اپنے کام کے بارے میں' : 'About Your Work',
            hint: isUrdu
                ? 'مثلاً اسلام آباد کے مختلف سیکٹرز میں 7 سال کا تجربہ'
                : 'e.g. 7 years residential experience in Islamabad sectors with genuine spare parts.',
            controller: _bioController,
            maxLines: 4,
            helperText: isUrdu
                ? 'اختیاری، زیادہ سے زیادہ 600 حروف'
                : 'Optional, up to 600 characters',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionHeader(
          title: isUrdu ? 'صارف کارڈ پیش نظارہ' : 'Customer Card Preview',
          subtitle: isUrdu
              ? 'تصدیق شدہ بیج صرف ایڈمن کی منظوری کے بعد نظر آئے گا'
              : 'Verified badge appears only after admin approval',
        ),
        const SizedBox(height: AppSpacing.sm),
        WorkerCard(
          name: userName,
          category: _category,
          area: _effectiveArea,
          ratePkr: _parsedRate > 0 ? _parsedRate : 1500,
          isVerified: false,
          skills: _skills,
        ),
      ],
    );
  }
}
