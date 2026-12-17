import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../providers/worker_provider.dart';
import '../widgets/skills_selector.dart';

class WorkerProfileEditScreen extends StatefulWidget {
  const WorkerProfileEditScreen({super.key});

  @override
  State<WorkerProfileEditScreen> createState() =>
      _WorkerProfileEditScreenState();
}

class _WorkerProfileEditScreenState extends State<WorkerProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late ServiceCategory _category;
  late List<String> _skills;
  late final TextEditingController _areaController;
  late final TextEditingController _rateController;
  late final TextEditingController _bioController;
  String? _skillsError;

  @override
  void initState() {
    super.initState();
    final profile = context.read<WorkerProvider>().profile;
    _category = profile?.category ?? ServiceCategory.electrician;
    _skills = List<String>.from(profile?.skills ?? const []);
    _areaController = TextEditingController(
      text: profile?.area ?? AppConstants.serviceAreas.first,
    );
    _rateController = TextEditingController(
      text: profile != null && profile.rate > 0 ? profile.rate.toString() : '',
    );
    _bioController = TextEditingController(text: profile?.bio ?? '');
  }

  @override
  void dispose() {
    _areaController.dispose();
    _rateController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final formValid = _formKey.currentState?.validate() ?? false;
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
    if (!formValid) return;

    final workerProvider = context.read<WorkerProvider>();
    final ok = await workerProvider.saveProfile(
      category: _category,
      skills: _skills,
      rate: int.parse(_rateController.text.trim()),
      area: _areaController.text.trim(),
      bio: _bioController.text.trim(),
    );

    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        message: context.trRead(
          'Profile updated successfully.',
          'پروفائل کامیابی سے اپ ڈیٹ ہو گئی۔',
        ),
        type: AppSnackBarType.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workerProvider = context.watch<WorkerProvider>();
    final isUrdu = context.isUrduLocale;
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: Text(isUrdu ? 'پروفائل میں ترمیم کریں' : 'Edit Worker Profile'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.sm,
              AppSpacing.screenPadding,
              AppSpacing.xl,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  InlineErrorBanner(
                    message: workerProvider.actionError,
                    onDismiss: workerProvider.clearActionError,
                  ),
                  SectionHeader(
                    title: isUrdu ? 'پیشہ منتخب کریں' : 'Trade Category',
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: ServiceCategory.values.map((cat) {
                      return CategoryChip(
                        label: cat.localizedLabel(isUrdu),
                        icon: cat.icon,
                        selected: _category == cat,
                        onTap: () => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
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
                  const SizedBox(height: AppSpacing.md),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppTextField(
                          label: isUrdu
                              ? 'سروس کا علاقہ (اسلام آباد / راولپنڈی)'
                              : 'Service Area (Islamabad / Rawalpindi)',
                          hint: 'e.g. G-10, F-8, Saddar, Bahria Town',
                          controller: _areaController,
                          prefixIcon: Icons.location_on_outlined,
                          validator: (v) => v == null || v.trim().length < 2
                              ? context.trRead(
                                  'Enter your service area',
                                  'اپنے کام کا علاقہ درج کریں',
                                )
                              : null,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: 4,
                          children: AppConstants.serviceAreas.map((area) {
                            final active = _areaController.text.trim() == area;
                            return ActionChip(
                              label: Text(area),
                              backgroundColor: active
                                  ? colors.primaryContainer
                                  : semantic.surfaceSubtle,
                              side: BorderSide(
                                color: active ? colors.primary : semantic.border,
                              ),
                              onPressed: () {
                                setState(() => _areaController.text = area);
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: isUrdu
                              ? 'ابتدائی نرخ (PKR)'
                              : 'Starting Rate (PKR)',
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
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: isUrdu ? 'پیشہ ورانہ تعارف' : 'Professional Bio',
                          hint: isUrdu
                              ? 'اپنے تجربے اور مہارتوں کے بارے میں مختصر بتائیں'
                              : 'Share your years of experience and strengths',
                          controller: _bioController,
                          maxLines: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: isUrdu ? 'تبدیلیاں محفوظ کریں' : 'Save Changes',
                    icon: Icons.check_rounded,
                    isLoading: workerProvider.isSavingProfile,
                    onPressed: workerProvider.isSavingProfile ? null : _save,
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
