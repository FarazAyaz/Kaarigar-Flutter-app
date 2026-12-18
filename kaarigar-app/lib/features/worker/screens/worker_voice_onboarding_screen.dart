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
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../../chat/widgets/voice_record_sheet.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/providers/voice_agent_provider.dart';
import '../../voice_agent/services/voice_service.dart';
import '../models/worker_profile_model.dart';
import '../providers/worker_provider.dart';
import '../widgets/skills_selector.dart';

/// Complete Worker Voice Onboarding & AI Profile Extraction flow:
/// Step 0: Speak / type intro + interactive follow-up questions for missing info.
/// Step 1: Review, edit, and validate all 7 extracted fields before saving to DB.
/// Step 2: Optional profile/work photos and CNIC verification link.
class WorkerVoiceOnboardingScreen extends StatefulWidget {
  const WorkerVoiceOnboardingScreen({super.key});

  @override
  State<WorkerVoiceOnboardingScreen> createState() =>
      _WorkerVoiceOnboardingScreenState();
}

class _WorkerVoiceOnboardingScreenState
    extends State<WorkerVoiceOnboardingScreen> {
  static const List<String> _cities = [
    'Islamabad',
    'Rawalpindi',
    'Peshawar',
    'Lahore',
    'Karachi',
    'Multan',
    'Faisalabad',
    'Quetta',
  ];
  static const List<String> _hourPresets = [
    '9:00 AM - 6:00 PM',
    '8:00 AM - 8:00 PM',
    '10:00 AM - 7:00 PM',
    '24/7 Available',
  ];

  final _reviewFormKey = GlobalKey<FormState>();

  int _step = 0; // 0: Speak + follow-ups, 1: Review/edit, 2: Photos
  bool _isExtracting = false;
  bool _isDictating = false;
  bool _isDictatingFollowUp = false;
  bool _permissionPermanentlyDenied = false;
  String? _voiceError;
  String? _skillsError;

  // Keeps text that existed before the current mic session so long pauses
  // or multiple mic taps append words instead of wiping them out.
  String _dictationBaseText = '';
  String _livePartialTranscript = '';

  // Tracks fields the worker edited manually so AI re-extraction never overwrites them.
  final Set<String> _manuallyEditedFields = {};

  VoiceLocale _speechLocale = VoiceLocale.urdu;
  VoiceService? _voiceServiceRef;

  final _introCtrl = TextEditingController();
  final _followUpCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Islamabad');
  final _areaCtrl = TextEditingController(text: 'G-10');
  final _hoursCtrl = TextEditingController();
  final _rateCtrl = TextEditingController(text: '1000');
  final _expCtrl = TextEditingController(text: '3');
  final _bioCtrl = TextEditingController();

  final List<String> _collectedAnswers = [];
  ExtractedVoiceProfile? _extracted;

  ServiceCategory _category = ServiceCategory.electrician;
  List<String> _skills = [];
  ({Uint8List bytes, String fileName})? _profilePhoto;
  final List<({Uint8List bytes, String fileName})> _workPhotos = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authUser = context.read<AuthProvider>().user;
      final existing = context.read<WorkerProvider>().profile;
      final loc = context.read<LocaleProvider>();
      setState(() {
        _speechLocale = loc.isUrdu ? VoiceLocale.urdu : VoiceLocale.english;
        if (authUser != null && authUser.name.trim().isNotEmpty) {
          _nameCtrl.text = authUser.name.trim();
        }
        if (authUser != null && authUser.phone.trim().isNotEmpty) {
          _phoneCtrl.text = authUser.phone.trim();
        }
        if (existing != null) {
          _category = existing.category;
          _skills = List<String>.from(existing.skills);
          _cityCtrl.text = existing.city.isNotEmpty ? existing.city : 'Islamabad';
          _areaCtrl.text = existing.area.isNotEmpty ? existing.area : 'G-10';
          _hoursCtrl.text = existing.workingHours;
          _rateCtrl.text = existing.rate > 0 ? existing.rate.toString() : '1000';
          _expCtrl.text = existing.experienceYears.toString();
          _bioCtrl.text = existing.bio;
        }
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voiceServiceRef = context.read<VoiceService>();
  }

  @override
  void dispose() {
    _voiceServiceRef?.stopListening();
    _introCtrl.dispose();
    _followUpCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _cityCtrl.dispose();
    _areaCtrl.dispose();
    _hoursCtrl.dispose();
    _rateCtrl.dispose();
    _expCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _speakText(String text, {bool? urduOverride}) {
    try {
      final voice = context.read<VoiceAgentProvider>();
      final useUrdu = urduOverride ?? (_speechLocale == VoiceLocale.urdu);
      voice.setLocale(useUrdu ? VoiceLocale.urdu : VoiceLocale.english);
      voice.speakConfirmation(text);
    } catch (_) {}
  }

  void _speakPrompt(LocaleProvider loc) {
    final followUp = _extracted?.nextFollowUp(loc.isUrdu);
    if (_step == 0 && followUp != null && followUp.isNotEmpty) {
      _speakText(followUp, urduOverride: loc.isUrdu);
      return;
    }
    _speakText(
      loc.isUrdu
          ? 'اپنا پورا نام، کام کی قسم، مہارتیں، کتنے سال کا تجربہ ہے، شہر، علاقہ اور کام کے اوقات بتائیں۔'
          : 'Tell us your full name, trade, skills, years of experience, city, working area, and available working hours.',
      urduOverride: loc.isUrdu,
    );
  }

  Future<void> _toggleSpeechCapture({
    required TextEditingController targetController,
    required bool isFollowUp,
    required LocaleProvider loc,
  }) async {
    final voiceService = context.read<VoiceService>();
    final currentlyActive = isFollowUp ? _isDictatingFollowUp : _isDictating;

    if (currentlyActive) {
      await voiceService.stopListening();
      if (mounted) {
        setState(() {
          _isDictating = false;
          _isDictatingFollowUp = false;
          _livePartialTranscript = '';
        });
      }
      return;
    }

    await voiceService.stopListening();
    setState(() {
      _voiceError = null;
      _permissionPermanentlyDenied = false;
      _livePartialTranscript = '';
    });

    final init = await voiceService.initializeSpeech();
    if (!mounted) return;
    if (!init.available) {
      setState(() {
        _permissionPermanentlyDenied = init.permanentlyDenied;
        _voiceError = init.message ??
            loc.t(
              'Speech recognition unavailable on this device. You can type your details below.',
              'اس فون پر آواز سے لکھنا دستیاب نہیں۔ آپ نیچے ٹائپ کر سکتے ہیں۔',
            );
      });
      return;
    }

    // Preserve any existing transcript so new speech appends smoothly without losing words.
    _dictationBaseText = targetController.text.trim();

    setState(() {
      _isDictating = !isFollowUp;
      _isDictatingFollowUp = isFollowUp;
      _livePartialTranscript = '';
    });

    await voiceService.startListening(
      locale: _speechLocale,
      onResult: (words, isFinal) {
        if (!mounted) return;
        final spoken = words.trim();
        setState(() {
          if (spoken.isNotEmpty) {
            final combined = _dictationBaseText.isEmpty
                ? spoken
                : '$_dictationBaseText $spoken';
            targetController.value = TextEditingValue(
              text: combined,
              selection: TextSelection.collapsed(offset: combined.length),
            );
            _livePartialTranscript = isFinal ? '' : spoken;
            if (isFinal) {
              _dictationBaseText = combined;
            }
          }
          if (isFinal) {
            _isDictating = false;
            _isDictatingFollowUp = false;
            _livePartialTranscript = '';
          }
        });
      },
      onError: (msg, _) {
        if (!mounted) return;
        setState(() {
          _isDictating = false;
          _isDictatingFollowUp = false;
          _livePartialTranscript = '';
          _voiceError = msg;
        });
      },
      onDone: () {
        if (!mounted) return;
        setState(() {
          _isDictating = false;
          _isDictatingFollowUp = false;
          _livePartialTranscript = '';
        });
      },
    );
  }

  Future<void> _recordVoiceIntro(LocaleProvider loc) async {
    final recorded = await VoiceRecordSheet.show(context, isUrdu: loc.isUrdu);
    if (recorded == null || !mounted) return;
    await _extract(
      audioBytes: recorded.bytes,
      audioFileName: recorded.fileName,
    );
  }

  void _applyExtractedToReviewFields(ExtractedVoiceProfile extracted) {
    final authUser = context.read<AuthProvider>().user;
    if (!_manuallyEditedFields.contains('fullName')) {
      if (extracted.fullName != null && extracted.fullName!.isNotEmpty) {
        _nameCtrl.text = extracted.fullName!;
      } else if (_nameCtrl.text.trim().isEmpty && authUser != null) {
        _nameCtrl.text = authUser.name;
      }
    }

    if (!_manuallyEditedFields.contains('phone')) {
      if (extracted.phone != null && extracted.phone!.isNotEmpty) {
        _phoneCtrl.text = extracted.phone!;
      } else if (_phoneCtrl.text.trim().isEmpty && authUser != null) {
        _phoneCtrl.text = authUser.phone;
      }
    }

    if (!_manuallyEditedFields.contains('category') &&
        extracted.category != null) {
      _category = extracted.category!;
    }
    if (!_manuallyEditedFields.contains('skills')) {
      if (extracted.skills.isNotEmpty) {
        _skills = List<String>.from(extracted.skills);
      } else if (_skills.isEmpty && extracted.suggestedSkills.isNotEmpty) {
        _skills = List<String>.from(extracted.suggestedSkills);
      }
    }
    if (!_manuallyEditedFields.contains('experienceYears') &&
        extracted.experienceYears != null) {
      _expCtrl.text = extracted.experienceYears.toString();
    }
    if (!_manuallyEditedFields.contains('city') &&
        extracted.city != null &&
        extracted.city!.isNotEmpty) {
      _cityCtrl.text = extracted.city!;
    }
    if (!_manuallyEditedFields.contains('area') &&
        extracted.area != null &&
        extracted.area!.isNotEmpty) {
      _areaCtrl.text = extracted.area!;
    }
    if (!_manuallyEditedFields.contains('workingHours') &&
        extracted.workingHours != null &&
        extracted.workingHours!.isNotEmpty) {
      _hoursCtrl.text = extracted.workingHours!;
    }
    if (!_manuallyEditedFields.contains('rate') && extracted.rate > 0) {
      _rateCtrl.text = extracted.rate.toString();
    }
    if (!_manuallyEditedFields.contains('bio') && extracted.bioEn.isNotEmpty) {
      _bioCtrl.text = extracted.bioEn;
    }
  }

  Future<void> _extract({
    Uint8List? audioBytes,
    String? audioFileName,
    bool appendFollowUpAnswer = false,
  }) async {
    await _voiceServiceRef?.stopListening();
    if (!mounted) return;

    if (appendFollowUpAnswer) {
      final ans = _followUpCtrl.text.trim();
      if (ans.isEmpty) {
        showAppSnackBar(
          context,
          message: 'Please speak or type your follow-up answer first.',
          type: AppSnackBarType.warning,
        );
        return;
      }
      _collectedAnswers.add(ans);
      _followUpCtrl.clear();
    }

    final text = _introCtrl.text.trim();
    if (text.isEmpty && _collectedAnswers.isEmpty && audioBytes == null) {
      showAppSnackBar(
        context,
        message: 'Please speak, record audio, or type your introduction first.',
        type: AppSnackBarType.warning,
      );
      return;
    }

    setState(() {
      _isExtracting = true;
      _isDictating = false;
      _isDictatingFollowUp = false;
      _voiceError = null;
    });

    final workerProvider = context.read<WorkerProvider>();
    final loc = context.read<LocaleProvider>();
    final extracted = await workerProvider.extractProfileFromVoice(
      transcript: text,
      answers: List<String>.from(_collectedAnswers),
      locale: _speechLocale.bcp47,
      audioBytes: audioBytes,
      audioFileName: audioFileName,
    );

    if (!mounted) return;
    setState(() => _isExtracting = false);

    if (extracted == null) {
      showAppSnackBar(
        context,
        message: workerProvider.actionError ??
            'Could not extract profile details. Please try again.',
        type: AppSnackBarType.error,
      );
      return;
    }

    _applyExtractedToReviewFields(extracted);
    setState(() {
      _extracted = extracted;
      // If everything is complete, move directly to the Review & Confirm step!
      if (extracted.isComplete) {
        _step = 1;
      }
    });

    if (extracted.isComplete) {
      showAppSnackBar(
        context,
        message: loc.t(
          'All details extracted! Please review and confirm before saving.',
          'تمام تفصیلات نکل آئیں! محفوظ کرنے سے پہلے چیک اور تصدیق کر لیں۔',
        ),
        type: AppSnackBarType.success,
      );
    } else {
      final q = extracted.nextFollowUp(loc.isUrdu);
      if (q != null && q.isNotEmpty) {
        _speakText(q, urduOverride: loc.isUrdu);
      }
    }
  }

  Future<void> _saveConfirmedProfile() async {
    FocusScope.of(context).unfocus();
    final valid = _reviewFormKey.currentState?.validate() ?? false;
    if (_skills.isEmpty) {
      setState(() => _skillsError = 'Please select or add at least one skill.');
      return;
    }
    setState(() => _skillsError = null);
    if (!valid) return;

    final rate = int.parse(_rateCtrl.text.trim());
    final exp = int.parse(_expCtrl.text.trim());
    final fullName = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final city = _cityCtrl.text.trim();
    final area = _areaCtrl.text.trim();
    final workingHours = _hoursCtrl.text.trim();
    final bio = _bioCtrl.text.trim();

    final workerProvider = context.read<WorkerProvider>();
    final ok = await workerProvider.saveProfile(
      fullName: fullName,
      phone: phone.isNotEmpty ? phone : null,
      category: _category,
      skills: _skills,
      rate: rate,
      city: city,
      area: area,
      workingHours: workingHours,
      bio: bio,
      experienceYears: exp,
    );
    if (!mounted) return;

    if (ok) {
      HapticFeedback.mediumImpact();
      showAppSnackBar(
        context,
        message: context.read<LocaleProvider>().t(
              'Worker profile saved successfully!',
              'آپ کا کاریگر پروفائل کامیابی سے محفوظ ہو گیا!',
            ),
        type: AppSnackBarType.success,
      );
      setState(() => _step = 2);
    } else {
      final err = workerProvider.actionError;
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

  String _missingFieldLabel(String field, bool isUrdu) {
    return switch (field) {
      'fullName' => isUrdu ? 'پورا نام' : 'Full Name',
      'category' => isUrdu ? 'کام کی قسم' : 'Profession',
      'skills' => isUrdu ? 'مہارتیں' : 'Skills',
      'experienceYears' => isUrdu ? 'تجربہ' : 'Experience',
      'area' => isUrdu ? 'شہر / علاقہ' : 'City & Area',
      'workingHours' => isUrdu ? 'کام کے اوقات' : 'Working Hours',
      _ => field,
    };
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
        leading: const AppBackButton(),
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
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.screenPadding,
          AppSpacing.screenPadding,
          96,
        ),
        children: [
          ProgressStepper(
            steps: [
              loc.t('Speak', 'بولیں'),
              loc.t('Review & Save', 'تصدیق'),
              loc.t('Photos', 'تصاویر'),
            ],
            currentIndex: _step,
          ),
          const SizedBox(height: AppSpacing.md),

          if (_step == 0)
            _buildSpeakStep(context, theme, colors, sem, loc)
          else if (_step == 1)
            _buildReviewStep(context, theme, colors, sem, loc, workerProvider)
          else
            _buildPhotosStep(context, theme, colors, sem, loc, workerProvider),
        ],
      ),
    );
  }

  Widget _buildSpeakStep(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    AppSemanticColors sem,
    LocaleProvider loc,
  ) {
    final extracted = _extracted;
    final hasMissing = extracted != null && extracted.missingFields.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Speech input language switcher (Urdu / English)
        Row(
          children: VoiceLocale.values.map((vLoc) {
            final selected = _speechLocale == vLoc;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: vLoc == VoiceLocale.english ? AppSpacing.xs : 0,
                ),
                child: ChoiceChip(
                  label: Center(
                    child: Text(
                      vLoc == VoiceLocale.urdu
                          ? 'اردو / Roman Urdu'
                          : 'English (EN)',
                    ),
                  ),
                  selected: selected,
                  selectedColor: colors.primary,
                  labelStyle: theme.textTheme.labelMedium?.copyWith(
                    color: selected ? colors.onPrimary : sem.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  onSelected: _isExtracting || _isDictating
                      ? null
                      : (_) => setState(() => _speechLocale = vLoc),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Deep Teal Voice Capture Hero Card
        Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                AppColors.primary,
                AppColors.primaryDark,
                AppColors.primaryDeeper,
              ],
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
                    ? loc.t('Extracting Profile...', 'پروفائل تفصیلات نکالی جا رہی ہیں...')
                    : _isDictating
                        ? loc.t('Listening... Tap to Stop', 'سن رہا ہے... روکنے کے لیے دبائیں')
                        : loc.t('Tap to Speak Your Profile', 'بول کر اپنا پروفائل بتائیں'),
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                loc.t(
                  'Say your name, trade, skills, experience, city/area & working hours in Urdu, Roman Urdu, or English.',
                  'اپنا نام، کام، مہارتیں، تجربہ، شہر/علاقہ اور اوقاتِ کار اردو یا انگلش میں بولیں۔',
                ),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              GestureDetector(
                key: const ValueKey('voice_onboarding_mic_btn'),
                onTap: _isExtracting
                    ? null
                    : () => _toggleSpeechCapture(
                          targetController: _introCtrl,
                          isFollowUp: false,
                          loc: loc,
                        ),
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: (_isDictating ? sem.error : Colors.white)
                        .withValues(alpha: 0.16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        color: _isDictating ? sem.error : Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: _isExtracting
                          ? const Padding(
                              padding: EdgeInsets.all(22),
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: AppColors.primary,
                              ),
                            )
                          : Icon(
                              _isDictating
                                  ? Icons.stop_rounded
                                  : Icons.mic_rounded,
                              color:
                                  _isDictating ? Colors.white : AppColors.primary,
                              size: 38,
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_isDictating && _livePartialTranscript.isNotEmpty) ...[
                Container(
                  key: const ValueKey('voice_onboarding_live_partial'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '"$_livePartialTranscript"',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                loc.t(
                  'Example: "I am Imran Malik. I am a plumber from Peshawar. 5 years experience. Water pipes, taps and water motors. Starting rate 1000 rupees."',
                  'مثال: "میرا نام عمران ملک ہے، میں پشاور میں رہتا ہوں اور مجھے پلمبنگ کا 5 سال کا تجربہ ہے، پائپ اور موٹر کی مرمت، ریٹ 1000 روپے"',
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

        if (_voiceError != null) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            decoration: BoxDecoration(
              color: sem.warningSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: sem.warning.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _voiceError!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: sem.textPrimary,
                  ),
                ),
                if (_permissionPermanentlyDenied) ...[
                  const SizedBox(height: 6),
                  FilledButton.tonalIcon(
                    onPressed: () => DeviceVoiceService.openMicrophoneSettings(),
                    icon: const Icon(Icons.settings_rounded, size: 16),
                    label: Text(loc.t('Open App Settings', 'سیٹنگز کھولیں')),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

        // Transcript / Manual Text Input Card
        AppCard(
          borderRadius: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('voice_onboarding_intro_input'),
                controller: _introCtrl,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: loc.t(
                    'Spoken or Typed Introduction',
                    'بولی یا لکھی گئی تفصیلات',
                  ),
                  hintText:
                      'I am Imran Malik, plumber from Peshawar, 5 years experience, pipes, taps and water motors, starting rate 1000 rupees',
                  suffixIcon: _introCtrl.text.isNotEmpty
                      ? IconButton(
                          tooltip: loc.t('Clear transcript', 'صاف کریں'),
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: _isDictating
                              ? null
                              : () => setState(() {
                                    _introCtrl.clear();
                                    _dictationBaseText = '';
                                    _livePartialTranscript = '';
                                  }),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                key: const ValueKey('voice_onboarding_extract_btn'),
                label: loc.t(
                  'Extract Profile Information',
                  'پروفائل تفصیلات نکالیں',
                ),
                icon: Icons.auto_awesome_rounded,
                isLoading: _isExtracting,
                onPressed: _isExtracting ? null : () => _extract(),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: _isExtracting ? null : () => _recordVoiceIntro(loc),
                icon: const Icon(Icons.graphic_eq_rounded, size: 18),
                label: Text(
                  loc.t(
                    'Or record an audio clip instead',
                    'یا آڈیو کلپ ریکارڈ کریں',
                  ),
                ),
              ),
            ],
          ),
        ),

        // Extracted-so-far preview so the worker sees what AI understood from speech
        if (extracted != null) ...[
          const SizedBox(height: AppSpacing.md),
          _buildExtractedPreviewCard(theme, colors, sem, loc, extracted),
        ],

        // Interactive Follow-up Question Card when important fields are missing
        if (hasMissing) ...[
          const SizedBox(height: AppSpacing.md),
          _buildFollowUpCard(context, theme, colors, sem, loc, extracted),
        ],
      ],
    );
  }

  Widget _buildExtractedPreviewCard(
    ThemeData theme,
    ColorScheme colors,
    AppSemanticColors sem,
    LocaleProvider loc,
    ExtractedVoiceProfile extracted,
  ) {
    final items = <String>[
      if (extracted.fullName != null)
        '${loc.t('Name', 'نام')}: ${extracted.fullName}',
      if (extracted.category != null)
        '${loc.t('Trade', 'کام')}: ${loc.isUrdu ? extracted.category!.urduLabel : extracted.category!.label}',
      if (extracted.experienceYears != null)
        '${loc.t('Exp', 'تجربہ')}: ${extracted.experienceYears} ${loc.t('yrs', 'سال')}',
      if (extracted.city != null)
        '${loc.t('City', 'شہر')}: ${extracted.city}',
      if (extracted.area != null)
        '${loc.t('Area', 'علاقہ')}: ${extracted.area}',
      if (extracted.workingHours != null)
        '${loc.t('Hours', 'اوقات')}: ${extracted.workingHours}',
      if (extracted.rateExtracted)
        '${loc.t('Rate', 'ریٹ')}: Rs. ${extracted.rate}',
      if (extracted.phone != null)
        '${loc.t('Phone', 'فون')}: ${extracted.phone}',
      if (extracted.skills.isNotEmpty)
        '${loc.t('Skills', 'مہارتیں')}: ${extracted.skills.join(', ')}',
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    return AppCard(
      key: const ValueKey('voice_onboarding_extracted_preview'),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_outline_rounded,
                  color: sem.success, size: 18),
              const SizedBox(width: 6),
              Text(
                loc.t('Captured So Far', 'اب تک نکالی گئی تفصیلات'),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: sem.success,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: items
                .map(
                  (label) => Chip(
                    label: Text(label, style: theme.textTheme.labelSmall),
                    backgroundColor: sem.tealSurface,
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildFollowUpCard(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    AppSemanticColors sem,
    LocaleProvider loc,
    ExtractedVoiceProfile extracted,
  ) {
    final question = extracted.nextFollowUp(loc.isUrdu) ??
        loc.t(
          'Please share the remaining missing details below.',
          'براہ کرم باقی تفصیلات نیچے بتائیں۔',
        );

    return AppCard(
      key: const ValueKey('voice_onboarding_followup_card'),
      borderRadius: 20,
      backgroundColor: sem.tealSurface,
      borderColor: colors.primary.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline_rounded, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loc.t(
                    'A Few Details Are Missing',
                    'کچھ اہم تفصیلات باقی ہیں',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: loc.t('Listen to question', 'سوال سنیں'),
                onPressed: () => _speakText(question, urduOverride: loc.isUrdu),
                icon: Icon(Icons.volume_up_rounded, color: colors.primary),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: extracted.missingFields.map((field) {
              return Chip(
                avatar: Icon(Icons.info_outline, size: 14, color: sem.warning),
                label: Text(
                  '${loc.t('Missing', 'باقی')}: ${_missingFieldLabel(field, loc.isUrdu)}',
                  style: theme.textTheme.labelSmall,
                ),
                backgroundColor: sem.warningSurface,
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            question,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: sem.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('voice_onboarding_followup_input'),
                  controller: _followUpCtrl,
                  decoration: InputDecoration(
                    hintText: loc.t(
                      'Speak or type your answer...',
                      'اپنا جواب بولیں یا لکھیں...',
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: sem.surfaceElevated,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: loc.t('Speak answer', 'جواب بولیں'),
                style: IconButton.styleFrom(
                  backgroundColor:
                      _isDictatingFollowUp ? sem.error : colors.primary,
                ),
                onPressed: _isExtracting
                    ? null
                    : () => _toggleSpeechCapture(
                          targetController: _followUpCtrl,
                          isFollowUp: true,
                          loc: loc,
                        ),
                icon: Icon(
                  _isDictatingFollowUp ? Icons.stop_rounded : Icons.mic_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  key: const ValueKey('voice_onboarding_followup_submit'),
                  label: loc.t('Add Answer', 'جواب شامل کریں'),
                  size: AppButtonSize.medium,
                  isLoading: _isExtracting,
                  onPressed: _isExtracting
                      ? null
                      : () => _extract(appendFollowUpAnswer: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  key: const ValueKey('voice_onboarding_continue_review'),
                  label: loc.t('Edit Manually', 'خود درج کریں'),
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  onPressed: _isExtracting
                      ? null
                      : () => setState(() => _step = 1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewStep(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    AppSemanticColors sem,
    LocaleProvider loc,
    WorkerProvider workerProvider,
  ) {
    final extracted = _extracted;
    final usedFallback = extracted?.usedFallback ?? true;
    final notice = extracted?.fallbackNotice(loc.isUrdu);

    return Form(
      key: _reviewFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  loc.t('Review & Confirm Profile', 'پروفائل چیک اور تصدیق کریں'),
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _step = 0),
                icon: const Icon(Icons.mic_rounded, size: 16),
                label: Text(loc.t('Speak Again', 'دوبارہ بولیں')),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          // Honest AI vs Fallback Disclosure Banner
          if (extracted != null) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 4),
              decoration: BoxDecoration(
                color: usedFallback ? sem.warningSurface : sem.tealSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: (usedFallback ? sem.warning : colors.primary)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    usedFallback
                        ? Icons.rule_rounded
                        : Icons.auto_awesome_rounded,
                    color: usedFallback ? sem.warning : colors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          usedFallback
                              ? loc.t(
                                  'Rule-Based Fallback Extraction',
                                  'آف لائن / رول بیسڈ تفصیلات',
                                )
                              : loc.t(
                                  'AI-Extracted Profile',
                                  'AI سے نکالی گئی تفصیلات',
                                ),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: usedFallback ? sem.warning : colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notice ??
                              loc.t(
                                'Please review and edit every field below before saving.',
                                'محفوظ کرنے سے پہلے نیچے تمام تفصیلات چیک اور درست کر لیں۔',
                              ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          InlineErrorBanner(
            message: workerProvider.actionError,
            onDismiss: workerProvider.clearActionError,
          ),

          AppCard(
            borderRadius: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Full Name
                TextFormField(
                  key: const ValueKey('voice_review_name'),
                  controller: _nameCtrl,
                  onChanged: (_) => _manuallyEditedFields.add('fullName'),
                  decoration: InputDecoration(
                    labelText: loc.t('Full Name', 'پورا نام'),
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 2) {
                      return 'Please enter your full name (at least 2 characters).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. Mobile Number
                TextFormField(
                  key: const ValueKey('voice_review_phone'),
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => _manuallyEditedFields.add('phone'),
                  decoration: InputDecoration(
                    labelText: loc.t('Mobile Number', 'موبائل نمبر'),
                    hintText: '0300-1234567',
                    prefixIcon: const Icon(Icons.phone_outlined),
                  ),
                  validator: (v) {
                    final raw = (v ?? '').trim().replaceAll(RegExp(r'[\s-]'), '');
                    if (raw.isEmpty) return null;
                    if (!RegExp(r'^(\+92|0)?3\d{9}$').hasMatch(raw)) {
                      return 'Enter a valid Pakistani mobile number (e.g. 03001234567).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // 3. Profession / Service Category
                Text(
                  loc.t('Profession / Service Category', 'کام کی قسم'),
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
                      onSelected: (_) => setState(() {
                        _category = cat;
                        _manuallyEditedFields.add('category');
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),

                // 4. Skills & Expertise (reuses existing SkillsSelector)
                SkillsSelector(
                  category: _category,
                  selectedSkills: _skills,
                  errorText: _skillsError,
                  onChanged: (next) => setState(() {
                    _skills = next;
                    _manuallyEditedFields.add('skills');
                    if (next.isNotEmpty) _skillsError = null;
                  }),
                ),
                const SizedBox(height: AppSpacing.md),

                // 5. City & Working Area
                Text(
                  loc.t('City', 'شہر'),
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _cities.map((c) {
                    final selected =
                        _cityCtrl.text.trim().toLowerCase() == c.toLowerCase();
                    return ChoiceChip(
                      label: Text(c),
                      selected: selected,
                      selectedColor: colors.primary,
                      labelStyle: TextStyle(
                        color: selected ? colors.onPrimary : sem.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() {
                        _cityCtrl.text = c;
                        _manuallyEditedFields.add('city');
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('voice_review_city'),
                        controller: _cityCtrl,
                        onChanged: (_) => _manuallyEditedFields.add('city'),
                        decoration: InputDecoration(
                          labelText: loc.t('City', 'شہر'),
                        ),
                        validator: (v) => (v == null || v.trim().length < 2)
                            ? 'Enter city'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('voice_review_area'),
                        controller: _areaCtrl,
                        onChanged: (_) => _manuallyEditedFields.add('area'),
                        decoration: InputDecoration(
                          labelText: loc.t('Address / Area', 'پتہ / علاقہ'),
                          hintText: 'e.g. Hayatabad, G-10, Saddar',
                        ),
                        validator: (v) => (v == null || v.trim().length < 2)
                            ? 'Enter area'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: AppConstants.serviceAreas.map((a) {
                    final sel =
                        _areaCtrl.text.trim().toLowerCase() == a.toLowerCase();
                    return ChoiceChip(
                      label: Text(a, style: theme.textTheme.labelSmall),
                      selected: sel,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() {
                        _areaCtrl.text = a;
                        _manuallyEditedFields.add('area');
                        if (a == 'Saddar' ||
                            a == 'Satellite Town' ||
                            a == 'Bahria Town') {
                          _cityCtrl.text = 'Rawalpindi';
                          _manuallyEditedFields.add('city');
                        } else {
                          _cityCtrl.text = 'Islamabad';
                          _manuallyEditedFields.add('city');
                        }
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),

                // 6. Available Working Hours
                TextFormField(
                  key: const ValueKey('voice_review_hours'),
                  controller: _hoursCtrl,
                  onChanged: (_) => _manuallyEditedFields.add('workingHours'),
                  decoration: InputDecoration(
                    labelText: loc.t('Available Working Hours', 'کام کے اوقات'),
                    hintText: 'e.g. 9:00 AM - 6:00 PM',
                    prefixIcon: const Icon(Icons.schedule_rounded),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 3) {
                      return 'Please enter your available working hours.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _hourPresets.map((preset) {
                    return ActionChip(
                      label: Text(preset, style: theme.textTheme.labelSmall),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        _hoursCtrl.text = preset;
                        _manuallyEditedFields.add('workingHours');
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),

                // 7. Starting Rate & Years of Experience
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('voice_review_rate'),
                        controller: _rateCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => _manuallyEditedFields.add('rate'),
                        decoration: InputDecoration(
                          labelText:
                              loc.t('Starting Rate (PKR)', 'ریٹ (روپے)'),
                        ),
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 200 || n > 100000) {
                            return 'Enter 200–100,000';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        key: const ValueKey('voice_review_exp'),
                        controller: _expCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) =>
                            _manuallyEditedFields.add('experienceYears'),
                        decoration: InputDecoration(
                          labelText: loc.t('Experience (yrs)', 'تجربہ (سال)'),
                        ),
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 0 || n > 60) {
                            return 'Enter 0–60';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // 8. Short Professional Description
                TextFormField(
                  key: const ValueKey('voice_review_bio'),
                  controller: _bioCtrl,
                  maxLines: 3,
                  onChanged: (_) => _manuallyEditedFields.add('bio'),
                  decoration: InputDecoration(
                    labelText: loc.t(
                      'Short Professional Description',
                      'مختصر پیشہ ورانہ تعارف',
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().length < 5) {
                      return 'Please enter a short description (min 5 characters).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),

                AppButton(
                  key: const ValueKey('voice_review_save_btn'),
                  label: loc.t(
                    'Confirm & Save Profile',
                    'محفوظ کریں اور آگے بڑھیں',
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
        ],
      ),
    );
  }

  Widget _buildPhotosStep(
    BuildContext context,
    ThemeData theme,
    ColorScheme colors,
    AppSemanticColors sem,
    LocaleProvider loc,
    WorkerProvider workerProvider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          loc.t('Upload Work Photos', 'اپنی اور اپنے کام کی تصاویر لگائیں'),
          style: theme.textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          loc.t(
            'Your profile has been saved! Optionally add a profile photo and past work photos.',
            'آپ کا پروفائل محفوظ ہو گیا! اب چاہیں تو اپنی اور اپنے کام کی تصاویر شامل کریں۔',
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
                icon: Icon(
                  Icons.add_photo_alternate_outlined,
                  color: colors.primary,
                ),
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
    );
  }
}
