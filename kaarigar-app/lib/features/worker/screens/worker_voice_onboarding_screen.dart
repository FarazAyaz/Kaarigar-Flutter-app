import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../chat/widgets/voice_record_sheet.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../providers/worker_provider.dart';

/// Redesigned Voice Onboarding, AI Extraction, Profile Confirmation & Work Photos screen
/// matching the Deep Teal immersive voice capture reference.
class WorkerVoiceOnboardingScreen extends StatefulWidget {
  const WorkerVoiceOnboardingScreen({super.key});

  @override
  State<WorkerVoiceOnboardingScreen> createState() =>
      _WorkerVoiceOnboardingScreenState();
}

class _WorkerVoiceOnboardingScreenState
    extends State<WorkerVoiceOnboardingScreen> {
  int _step = 0; // 0: Voice intro, 1: Confirm/edit, 2: Photos
  bool _isExtracting = false;

  final _introCtrl = TextEditingController();
  final _rateCtrl = TextEditingController(text: '1000');
  final _expCtrl = TextEditingController(text: '5');
  final _bioCtrl = TextEditingController();

  ServiceCategory _category = ServiceCategory.electrician;
  String _area = 'G-10';
  List<String> _skills = ['House Wiring', 'Ceiling Fan Repair'];
  ({Uint8List bytes, String fileName})? _profilePhoto;
  final List<({Uint8List bytes, String fileName})> _workPhotos = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _introCtrl.dispose();
    _rateCtrl.dispose();
    _expCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _speakPrompt(LocaleProvider loc) {
    try {
      final voice = context.read<VoiceAgentProvider>();
      voice.setLocale(loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      voice.speakConfirmation(
        loc.isUrdu
            ? 'اپنا نام، کام کی قسم، کتنے سال کا تجربہ ہے اور کس علاقے میں کام کرتے ہیں بتائیں۔'
            : 'Tell us your name, your trade, years of experience, and the Islamabad or Rawalpindi areas you serve.',
      );
    } catch (_) {}
  }

  Future<void> _recordVoiceIntro(LocaleProvider loc) async {
    final recorded = await VoiceRecordSheet.show(context, isUrdu: loc.isUrdu);
    if (recorded == null || !mounted) return;
    await _extract(
      audioBytes: recorded.bytes,
      audioFileName: recorded.fileName,
    );
  }

  Future<void> _extract({
    Uint8List? audioBytes,
    String? audioFileName,
  }) async {
    final text = _introCtrl.text.trim();
    if (text.isEmpty && audioBytes == null) {
      showAppSnackBar(
        context,
        message: 'Record your voice or type a short introduction first.',
        type: AppSnackBarType.warning,
      );
      return;
    }

    setState(() => _isExtracting = true);
    final workerProvider = context.read<WorkerProvider>();
    final extracted = await workerProvider.extractProfileFromVoice(
      transcript: text,
      audioBytes: audioBytes,
      audioFileName: audioFileName,
    );
    if (!mounted) return;
    setState(() => _isExtracting = false);

    if (extracted != null) {
      setState(() {
        _category = extracted.category;
        _area = AppConstants.serviceAreas.contains(extracted.area)
            ? extracted.area
            : 'G-10';
        _rateCtrl.text = extracted.rate.toString();
        _expCtrl.text = extracted.experienceYears.toString();
        _skills = extracted.skills;
        _bioCtrl.text = extracted.bioEn.isNotEmpty
            ? extracted.bioEn
            : 'Experienced ${extracted.category.label} in $_area.';
        _step = 1;
      });
    } else if (workerProvider.actionError != null) {
      showAppSnackBar(
        context,
        message: workerProvider.actionError!,
        type: AppSnackBarType.error,
      );
    }
  }

  Future<void> _saveConfirmedProfile() async {
    final rate = int.tryParse(_rateCtrl.text.trim()) ?? 1000;
    final exp = int.tryParse(_expCtrl.text.trim()) ?? 3;
    final bio = _bioCtrl.text.trim().isNotEmpty
        ? _bioCtrl.text.trim()
        : 'Experienced ${_category.label} serving $_area and nearby areas.';

    final ok = await context.read<WorkerProvider>().saveProfile(
          category: _category,
          skills: _skills.isNotEmpty ? _skills : ['General Repair'],
          rate: rate.clamp(300, 50000),
          area: _area,
          bio: bio,
          experienceYears: exp.clamp(0, 50),
        );
    if (!mounted) return;
    if (ok) {
      HapticFeedback.mediumImpact();
      setState(() => _step = 2);
    } else {
      final err = context.read<WorkerProvider>().actionError;
      if (err != null) {
        showAppSnackBar(context, message: err, type: AppSnackBarType.error);
      }
    }
  }

  Future<void> _pickProfilePhoto() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      setState(() => _profilePhoto = (bytes: bytes, fileName: picked.name));
    } catch (_) {}
  }

  Future<void> _pickWorkPhoto() async {
    if (_workPhotos.length >= 3) return;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      setState(() => _workPhotos.add((bytes: bytes, fileName: picked.name)));
    } catch (_) {}
  }

  Future<void> _uploadPhotosAndContinue({required bool goVerify}) async {
    if (_profilePhoto != null || _workPhotos.isNotEmpty) {
      final ok = await context.read<WorkerProvider>().uploadPhotos(
            profilePhoto: _profilePhoto,
            workPhotos: _workPhotos,
          );
      if (!mounted) return;
      if (!ok) {
        showAppSnackBar(
          context,
          message: context.read<WorkerProvider>().actionError ??
              'Could not upload photos.',
          type: AppSnackBarType.error,
        );
        return;
      }
    }
    if (!mounted) return;
    if (goVerify) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.workerVerification);
    } else {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final loc = context.watch<LocaleProvider>();
    final workerProvider = context.watch<WorkerProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('Voice Profile Setup', 'آواز سے پروفائل بنائیں')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: ListenButton(
                isUrdu: loc.isUrdu,
                onTap: () => _speakPrompt(loc),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          ProgressStepper(
            steps: [
              loc.t('Speak', 'بولیں'),
              loc.t('Confirm', 'تصدیق'),
              loc.t('Photos', 'تصاویر'),
            ],
            currentIndex: _step,
          ),
          const SizedBox(height: AppSpacing.lg),

          if (_step == 0) ...[
            // Immersive Deep Teal Voice Capture Hero Card matching reference
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark, AppColors.primaryDeeper],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Text(
                    _isExtracting
                        ? loc.t('Analyzing Voice...', 'آواز کا تجزیہ ہو رہا ہے...')
                        : loc.t('Tap to Speak', 'بولنے کے لیے دبائیں'),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    loc.t(
                      'Tell us your trade, years of experience & Islamabad/Rawalpindi areas.',
                      'اپنا کام، تجربہ اور علاقہ بتائیں۔',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  GestureDetector(
                    onTap: _isExtracting ? null : () => _recordVoiceIntro(loc),
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: _isExtracting
                              ? const Padding(
                                  padding: EdgeInsets.all(24),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: AppColors.primary,
                                  ),
                                )
                              : const Icon(
                                  Icons.mic_rounded,
                                  color: AppColors.primary,
                                  size: 40,
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Decorative waveform bars
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [10, 22, 16, 30, 18, 28, 14, 24, 12]
                        .map(
                          (h) => Container(
                            width: 4,
                            height: h.toDouble(),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    loc.t(
                      'Example: "Mera naam Asif hai, 7 saal se bijli ka kaam karta hoon, G-11 aur G-10 mein"',
                      'مثال: "میرا نام آصف ہے، 7 سال سے بجلی کا کام کرتا ہوں، G-11 اور G-10 میں"',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.primarySoftLight,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _introCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: loc.t('Or type your intro here', 'یا یہاں لکھ دیں'),
                      hintText:
                          'Mera naam Bilal hai, 8 saal se AC ka kaam karta hoon G-10 mein...',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppButton(
                    label: loc.t('Build Profile with AI', 'AI سے پروفائل بنائیں'),
                    icon: Icons.auto_awesome_rounded,
                    isLoading: _isExtracting,
                    onPressed: _isExtracting ? null : () => _extract(),
                  ),
                ],
              ),
            ),
          ] else if (_step == 1) ...[
            Text(
              loc.t('Confirm Your Profile', 'اپنی تفصیلات کی تصدیق کریں'),
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    loc.t('Trade / Category', 'کام کی قسم'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ServiceCategory.values.map((cat) {
                      final sel = _category == cat;
                      return ChoiceChip(
                        label: Text(loc.isUrdu ? cat.urduLabel : cat.label),
                        selected: sel,
                        selectedColor: colors.primary,
                        labelStyle: TextStyle(
                          color: sel ? colors.onPrimary : sem.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: _area,
                    decoration: InputDecoration(
                      labelText: loc.t('Primary Area', 'علاقہ'),
                    ),
                    items: AppConstants.serviceAreas
                        .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _area = v);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _rateCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText:
                                loc.t('Starting Rate (PKR)', 'ریٹ (روپے)'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _expCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: loc.t('Experience (yrs)', 'تجربہ (سال)'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _bioCtrl,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: loc.t('Short Bio', 'تعارف'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: loc.t(
                      'Confirm & Continue to Photos',
                      'محفوظ کریں اور تصاویر لگائیں',
                    ),
                    trailingIcon: Icons.arrow_forward_rounded,
                    isLoading: workerProvider.isSavingProfile,
                    onPressed: workerProvider.isSavingProfile
                        ? null
                        : _saveConfirmedProfile,
                  ),
                ],
              ),
            ),
          ] else ...[
            Text(
              loc.t('Upload Work Photos', 'اپنی اور اپنے کام کی تصاویر لگائیں'),
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              loc.t(
                'Show customers your profile photo and completed work quality.',
                'گاہکوں کو اپنے کام کا معیار دکھائیں۔',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickProfilePhoto,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      _profilePhoto != null
                          ? Icons.check_circle_rounded
                          : Icons.person_outline_rounded,
                      color: _profilePhoto != null ? sem.success : colors.primary,
                    ),
                    label: Text(
                      _profilePhoto != null
                          ? loc.t(
                              'Profile photo selected',
                              'پروفائل تصویر منتخب ہے',
                            )
                          : loc.t('Pick Profile Photo', 'پروفائل تصویر لگائیں'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: _workPhotos.length >= 3 ? null : _pickWorkPhoto,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(Icons.add_photo_alternate_outlined,
                        color: colors.primary),
                    label: Text(
                      loc.t(
                        '+ Add Work Photos (${_workPhotos.length}/3)',
                        '+ کام کی تصاویر (${_workPhotos.length}/3)',
                      ),
                    ),
                  ),
                  if (_workPhotos.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 84,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _workPhotos.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            _workPhotos[i].bytes,
                            width: 96,
                            height: 84,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: loc.t(
                      'Upload & Verify CNIC',
                      'اپلوڈ کریں اور شناختی کارڈ تصدیق کریں',
                    ),
                    icon: Icons.verified_user_outlined,
                    isLoading: workerProvider.isUploadingPhotos,
                    onPressed: workerProvider.isUploadingPhotos
                        ? null
                        : () => _uploadPhotosAndContinue(goVerify: true),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: loc.t('Finish for now', 'ابھی مکمل کریں'),
                    variant: AppButtonVariant.outline,
                    onPressed: workerProvider.isUploadingPhotos
                        ? null
                        : () => _uploadPhotosAndContinue(goVerify: false),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
