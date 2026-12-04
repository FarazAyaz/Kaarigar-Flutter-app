import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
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
      setState(() => _skillsError = 'Please select or add at least one skill');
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
        message: 'Profile updated successfully.',
        type: AppSnackBarType.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final workerProvider = context.watch<WorkerProvider>();
    final colors = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(title: const Text('Edit Worker Profile')),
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
                  const SectionHeader(title: 'Trade Category'),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: ServiceCategory.values.map((cat) {
                      return CategoryChip(
                        label: cat.label,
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
                          label: 'Service Area (Islamabad / Rawalpindi)',
                          hint: 'e.g. G-10, F-8, Saddar, Bahria Town',
                          controller: _areaController,
                          prefixIcon: Icons.location_on_outlined,
                          validator: (v) => v == null || v.trim().length < 2
                              ? 'Enter your service area'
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
                          label: 'Starting Rate (PKR)',
                          hint: 'e.g. 1500',
                          controller: _rateController,
                          prefixIcon: Icons.payments_outlined,
                          keyboardType: TextInputType.number,
                          validator: (val) {
                            final numVal = int.tryParse(val?.trim() ?? '');
                            if (numVal == null) {
                              return 'Enter a valid whole number in PKR';
                            }
                            if (numVal < 200) return 'Minimum rate is Rs. 200';
                            if (numVal > 100000) {
                              return 'Maximum rate is Rs. 100,000';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Professional Bio',
                          hint: 'Share your years of experience and strengths',
                          controller: _bioController,
                          maxLines: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Save Changes',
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
