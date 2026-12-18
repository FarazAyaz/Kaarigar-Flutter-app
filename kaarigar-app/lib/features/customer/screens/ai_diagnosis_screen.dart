import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../chat/widgets/voice_record_sheet.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/services/voice_service.dart';
import '../data/customer_repository.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';
import '../widgets/booking_auth_gate.dart';
import '../widgets/estimated_price_card.dart';

/// Safe, bilingual (English + Urdu / Roman Urdu) AI Problem Diagnosis screen.
///
/// Helps customers describe a home-service issue via text, live voice input,
/// or photos, asks clarifying follow-up questions, prioritizes safety for
/// dangerous hazards, distinguishes safe basic checks from professional work,
/// and hands off cleanly to the existing worker search & booking flow.
class AiDiagnosisScreen extends StatefulWidget {
  const AiDiagnosisScreen({
    super.key,
    this.initialText,
    this.autoPickPhoto = false,
  });

  final String? initialText;
  final bool autoPickPhoto;

  @override
  State<AiDiagnosisScreen> createState() => _AiDiagnosisScreenState();
}

class _AiDiagnosisScreenState extends State<AiDiagnosisScreen> {
  final TextEditingController _textCtrl = TextEditingController();
  final TextEditingController _followUpCtrl = TextEditingController();
  final TextEditingController _areaCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<({Uint8List bytes, String fileName})> _photos = [];
  final List<String> _followUpAnswers = [];
  final List<String> _priceAnswers = [];

  ServiceCategory? _selectedCategory;
  RecordedVoiceNote? _voiceNote;
  AiDiagnosisModel? _diagnosis;
  FairPriceEstimateModel? _priceEstimate;
  BookingUrgency _selectedUrgency = BookingUrgency.now;

  String _selectedCity = 'Islamabad';
  String? _selectedComplexity; // null (auto) | simple | standard | complex
  bool _customerProvidesMaterials = false;
  bool _isEstimatingPrice = false;
  String? _priceError;

  bool _isAnalyzing = false;
  bool _isListening = false;
  bool _voicePermanentlyDenied = false;
  VoiceLocale _voiceLocale = VoiceLocale.urdu;
  String? _voiceError;
  String? _error;
  bool _authRequired = false;

  AuthProvider? _maybeAuthProvider() {
    try {
      return context.read<AuthProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  late final VoiceService _voiceService;
  bool _voiceServiceBound = false;

  static const _sampleProblems = <({String en, String ur})>[
    (
      en: 'AC thanda nahi kar raha',
      ur: 'اے سی ٹھنڈا نہیں کر رہا',
    ),
    (
      en: 'Water is leaking from kitchen pipe',
      ur: 'کچن کے پائپ سے پانی لیک ہو رہا ہے',
    ),
    (
      en: 'Electricity breaker keeps tripping',
      ur: 'بجلی کا بریکر بار بار ٹرپ ہو رہا ہے',
    ),
    (
      en: 'Darwaza band nahi ho raha / lock jam',
      ur: 'دروازہ بند نہیں ہو رہا یا تالا جام ہے',
    ),
    (
      en: 'Car battery dead, start nahi ho rahi',
      ur: 'گاڑی اسٹارٹ نہیں ہو رہی، بیٹری کمزور ہے',
    ),
    (
      en: 'Wall paint peeling and dampness',
      ur: 'دیوار کا پینٹ اکھڑ رہا ہے اور نمی ہے',
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialText != null && widget.initialText!.trim().isNotEmpty) {
      _textCtrl.text = widget.initialText!.trim();
    }
    if (widget.autoPickPhoto) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _pickPhoto(ImageSource.gallery));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_voiceServiceBound) {
      _voiceService = context.read<VoiceService>();
      final isUrdu = context.read<LocaleProvider>().isUrdu;
      _voiceLocale = isUrdu ? VoiceLocale.urdu : VoiceLocale.english;
      _voiceServiceBound = true;
    }
  }

  @override
  void dispose() {
    if (_voiceServiceBound) {
      _voiceService.stopListening();
      _voiceService.stopSpeaking();
    }
    _textCtrl.dispose();
    _followUpCtrl.dispose();
    _areaCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleLiveVoiceInput() async {
    if (_isAnalyzing) return;

    if (_isListening) {
      await _voiceService.stopListening();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    setState(() {
      _voiceError = null;
      _voicePermanentlyDenied = false;
    });

    final init = await _voiceService.initializeSpeech();
    if (!mounted) return;

    if (!init.available) {
      setState(() {
        _voiceError = init.message ??
            'Speech recognition is unavailable on this device. Please type below.';
        _voicePermanentlyDenied = init.permanentlyDenied;
      });
      return;
    }

    setState(() => _isListening = true);
    HapticFeedback.selectionClick();

    await _voiceService.startListening(
      locale: _voiceLocale,
      onResult: (words, isFinal) {
        if (!mounted) return;
        final cleaned = words.trim();
        if (cleaned.isNotEmpty) {
          _textCtrl.text = cleaned;
          _textCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: _textCtrl.text.length),
          );
        }
        setState(() {
          _error = null;
          if (isFinal) _isListening = false;
        });
      },
      onError: (msg, isPerm) {
        if (!mounted) return;
        setState(() {
          _isListening = false;
          _voiceError = msg;
          if (isPerm) _voicePermanentlyDenied = false;
        });
      },
      onDone: () {
        if (!mounted) return;
        if (_isListening) setState(() => _isListening = false);
      },
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_photos.length >= 3) return;
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _photos.add((bytes: bytes, fileName: picked.name));
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not access photo on this device.');
    }
  }

  Future<void> _recordVoiceNote() async {
    final loc = context.read<LocaleProvider>();
    final note = await VoiceRecordSheet.show(context, isUrdu: loc.isUrdu);
    if (note == null || !mounted) return;
    setState(() {
      _voiceNote = note;
      _error = null;
    });
  }

  Future<void> _runDiagnosis({bool resetFollowUps = false}) async {
    final loc = context.read<LocaleProvider>();
    final repo = context.read<CustomerRepository>();
    final locale = loc.isUrdu ? 'ur' : 'en';

    final auth = _maybeAuthProvider();
    if (auth != null && !auth.isAuthenticated) {
      setState(() {
        _authRequired = true;
        _error = loc.t(
          'Please sign in with your customer account to use AI Diagnosis.',
          'AI تشخیص استعمال کرنے کے لیے براہ کرم اپنے کسٹمر اکاؤنٹ سے سائن ان کریں۔',
        );
      });
      await showDiagnosisAuthPrompt(context);
      return;
    }

    if (_isListening) {
      await _voiceService.stopListening();
      if (!mounted) return;
      setState(() => _isListening = false);
    }

    final text = _textCtrl.text.trim();
    if (text.isEmpty &&
        _photos.isEmpty &&
        _voiceNote == null &&
        _followUpAnswers.isEmpty) {
      setState(() {
        _error = loc.t(
          'Please describe the problem by typing, speaking, or adding a photo.',
          'براہ کرم مسئلہ لکھ کر، بول کر یا تصویر لگا کر بیان کریں۔',
        );
      });
      return;
    }

    if (resetFollowUps) {
      _followUpAnswers.clear();
      _followUpCtrl.clear();
    }

    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _isAnalyzing = true;
      _error = null;
      _authRequired = false;
    });

    try {
      final result = await repo.diagnoseProblem(
        text: text,
        categoryHint: _selectedCategory,
        answers: List<String>.from(_followUpAnswers),
        photos: _photos,
        audioBytes: _voiceNote?.bytes,
        audioFileName: _voiceNote?.fileName,
        locale: locale,
      );
      if (!mounted) return;
      setState(() {
        _diagnosis = result;
        _selectedUrgency = result.urgencySuggestion;
        _priceEstimate = null;
        _priceError = null;
        _priceAnswers.clear();
        _isAnalyzing = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isUnauthorized) {
        setState(() {
          _authRequired = true;
          _error = loc.t(
            'Your session has expired. Please sign in again to analyze photos.',
            'آپ کا سیشن ختم ہو گیا ہے۔ تصویر کی تشخیص کے لیے براہ کرم دوبارہ سائن ان کریں۔',
          );
          _isAnalyzing = false;
        });
        await showDiagnosisAuthPrompt(context, isSessionExpired: true);
        return;
      }
      setState(() {
        _authRequired = false;
        _error = e.message;
        _isAnalyzing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = loc.t(
          'Could not complete diagnosis. Please check your connection and try again.',
          'تشخیص مکمل نہیں ہو سکی۔ براہ کرم انٹرنیٹ چیک کریں اور دوبارہ کوشش کریں۔',
        );
        _isAnalyzing = false;
      });
    }
  }

  Future<void> _submitFollowUpAnswer([String? quickAnswer]) async {
    final answer = (quickAnswer ?? _followUpCtrl.text).trim();
    if (answer.isEmpty || _isAnalyzing) return;
    setState(() {
      _followUpAnswers.add(answer);
      _followUpCtrl.clear();
    });
    await _runDiagnosis(resetFollowUps: false);
  }

  void _resetDiagnosis() {
    _voiceService.stopSpeaking();
    setState(() {
      _diagnosis = null;
      _priceEstimate = null;
      _priceError = null;
      _priceAnswers.clear();
      _followUpAnswers.clear();
      _followUpCtrl.clear();
      _error = null;
    });
  }

  Future<void> _requestFairPriceEstimate({bool resetAnswers = false}) async {
    final diag = _diagnosis;
    if (diag == null || _isEstimatingPrice) return;
    final loc = context.read<LocaleProvider>();
    final repo = context.read<CustomerRepository>();

    if (resetAnswers) {
      _priceAnswers.clear();
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isEstimatingPrice = true;
      _priceError = null;
    });

    try {
      final result = await repo.estimateFairPrice(
        category: diag.category,
        problemDescription: [
          _textCtrl.text.trim(),
          ..._followUpAnswers,
        ].where((e) => e.isNotEmpty).join('. '),
        diagnosisTitle: diag.issueTitleEn.isNotEmpty
            ? diag.issueTitleEn
            : diag.issueTitle,
        diagnosisSummary: diag.summaryEn.isNotEmpty
            ? diag.summaryEn
            : diag.explanation,
        city: _selectedCity,
        area: _areaCtrl.text.trim(),
        complexity: _selectedComplexity,
        materialsProvidedByCustomer: _customerProvidesMaterials,
        answers: List<String>.from(_priceAnswers),
        locale: loc.isUrdu ? 'ur' : 'en',
      );
      if (!mounted) return;
      setState(() {
        _priceEstimate = result;
        _isEstimatingPrice = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _priceError = e.message;
        _isEstimatingPrice = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _priceError = loc.t(
          'Could not calculate a price estimate right now. Please try again.',
          'اس وقت قیمت کا اندازہ نہیں لگایا جا سکا۔ براہ کرم دوبارہ کوشش کریں۔',
        );
        _isEstimatingPrice = false;
      });
    }
  }

  Future<void> _handlePriceFollowUp(String field, String answer) async {
    final cleaned = answer.trim();
    if (cleaned.isEmpty) return;

    setState(() {
      if (field == 'area') {
        _areaCtrl.text = cleaned;
        if (cleaned.toLowerCase().contains('rawalpindi') ||
            cleaned.contains('راولپنڈی')) {
          _selectedCity = 'Rawalpindi';
        } else if (cleaned.toLowerCase().contains('islamabad') ||
            cleaned.contains('اسلام آباد')) {
          _selectedCity = 'Islamabad';
        }
      } else if (field == 'complexity') {
        final lower = cleaned.toLowerCase();
        if (lower.contains('already have') || cleaned.contains('موجود')) {
          _customerProvidesMaterials = true;
        } else if (lower.contains('minor') ||
            lower.contains('small') ||
            cleaned.contains('معمولی')) {
          _selectedComplexity = 'simple';
        } else if (lower.contains('major') ||
            lower.contains('multi') ||
            cleaned.contains('بڑا')) {
          _selectedComplexity = 'complex';
        } else {
          _selectedComplexity = 'standard';
        }
      }
      _priceAnswers.add(cleaned);
    });

    await _requestFairPriceEstimate(resetAnswers: false);
  }

  void _findMatchingWorkers() {
    final diag = _diagnosis;
    if (diag == null) return;
    final combinedDesc = [
      if (diag.transcript != null && diag.transcript!.trim().isNotEmpty)
        diag.transcript!.trim(),
      if (_textCtrl.text.trim().isNotEmpty) _textCtrl.text.trim(),
      ..._followUpAnswers,
    ].join(' — ');

    final customerProvider = context.read<CustomerProvider>();
    customerProvider.setActiveDiagnosis(
      diag.copyWith(
        urgencySuggestion: _selectedUrgency,
        transcript: combinedDesc.isNotEmpty ? combinedDesc : diag.transcript,
      ),
    );
    customerProvider.setActivePriceEstimate(_priceEstimate);
    customerProvider.applyFilters(
      customerProvider.filters.copyWith(
        category: diag.category,
        availableNow: _selectedUrgency == BookingUrgency.now,
        verifiedOnly: true,
        sort: 'distance',
      ),
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final loc = context.watch<LocaleProvider>();
    final isUrdu = loc.isUrdu;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(loc.t('AI Diagnosis', 'AI تشخیص')),
        actions: [
          if (_diagnosis != null && !_isAnalyzing)
            TextButton(
              onPressed: _resetDiagnosis,
              child: Text(loc.t('New', 'نیا')),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.md,
          AppSpacing.screenPadding,
          96,
        ),
        children: [
          // Header badge (troubleshooting & service guidance — no price claims)
          Row(
            children: [
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: sem.tealSurface,
                    borderRadius: AppSpacing.borderRadiusPill,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: colors.primary,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          loc.t(
                            'AI Troubleshooting & Trade Guidance',
                            'AI خرابی کی تشخیص اور کاریگر کی رہنمائی',
                          ),
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _diagnosis == null
                ? loc.t(
                    'Tell us what went wrong',
                    'اپنے گھر یا گاڑی کا مسئلہ بتائیں',
                  )
                : loc.t('Diagnosis & Safe Guidance', 'تشخیص اور محفوظ رہنمائی'),
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            loc.t(
              'Describe in Urdu, Roman Urdu, or English — by typing, speaking, or adding a photo.',
              'اردو، رومن اردو یا انگلش میں لکھیں، بولیں یا تصویر شامل کریں۔',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: sem.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Input Card
          _buildInputCard(context, loc, isUrdu),

          // Loading Card
          if (_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              key: const ValueKey('diagnosis_loading_card'),
              backgroundColor: sem.tealSurface,
              borderColor: colors.primary.withValues(alpha: 0.3),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  CircularProgressIndicator(color: colors.primary),
                  const SizedBox(height: 14),
                  Text(
                    loc.t(
                      'Checking safety hazards, possible causes, and the right Kaarigar trade...',
                      'حفاظتی خطرات، ممکنہ وجوہات اور درست کاریگر کا جائزہ لیا جا رہا ہے...',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],

          // Error Card with Retry
          if (_error != null && !_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.md),
            AppCard(
              key: const ValueKey('diagnosis_error_card'),
              backgroundColor: sem.errorSurface,
              borderColor: sem.error.withValues(alpha: 0.35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.error_outline_rounded, color: sem.error),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: sem.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerRight,
                    child: _authRequired
                        ? FilledButton.icon(
                            key: const ValueKey('diagnosis_sign_in_btn'),
                            onPressed: () => Navigator.of(context).pushNamed(
                              AppRoutes.login,
                            ),
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: Text(loc.t('Sign In', 'سائن ان کریں')),
                          )
                        : OutlinedButton.icon(
                            key: const ValueKey('diagnosis_retry_btn'),
                            onPressed: () =>
                                _runDiagnosis(resetFollowUps: false),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(loc.t('Try Again', 'دوبارہ کوشش کریں')),
                          ),
                  ),
                ],
              ),
            ),
          ],

          // Diagnosis Result Cards
          if (_diagnosis != null && !_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.lg),
            ..._buildResultCards(context, _diagnosis!, loc, isUrdu),
          ],
        ],
      ),
    );
  }

  Widget _buildInputCard(
    BuildContext context,
    LocaleProvider loc,
    bool isUrdu,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return AppCard(
      borderRadius: 20,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Live Voice Input Row (reuses VoiceService)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isListening ? sem.errorSurface : sem.tealSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: (_isListening ? sem.error : colors.primary)
                    .withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    InkWell(
                      key: const ValueKey('diagnosis_live_mic_btn'),
                      onTap: _isAnalyzing ? null : _toggleLiveVoiceInput,
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _isListening ? sem.error : colors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _isListening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isListening
                                ? loc.t(
                                    'Listening... tap to stop',
                                    'سن رہے ہیں... روکنے کے لیے دبائیں',
                                  )
                                : loc.t(
                                    'Speak your problem',
                                    'اپنا مسئلہ بول کر بتائیں',
                                  ),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: _isListening ? sem.error : colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            loc.t(
                              'Uses live speech-to-text (Urdu / English)',
                              'اردو یا انگلش میں براہ راست آواز سے لکھیں',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    // Voice language quick toggle
                    SegmentedButton<VoiceLocale>(
                      showSelectedIcon: false,
                      style: const ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      segments: const [
                        ButtonSegment(
                          value: VoiceLocale.urdu,
                          label: Text('اردو'),
                        ),
                        ButtonSegment(
                          value: VoiceLocale.english,
                          label: Text('EN'),
                        ),
                      ],
                      selected: {_voiceLocale},
                      onSelectionChanged: _isListening
                          ? null
                          : (s) => setState(() => _voiceLocale = s.first),
                    ),
                  ],
                ),
                if (_voiceError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _voiceError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: sem.error,
                    ),
                  ),
                  if (_voicePermanentlyDenied) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            DeviceVoiceService.openMicrophoneSettings(),
                        icon: const Icon(Icons.settings_outlined, size: 16),
                        label: Text(
                          loc.t('Open Settings', 'سیٹنگز کھولیں'),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // 2. Problem Description Text Field
          TextField(
            key: const ValueKey('diagnosis_problem_input'),
            controller: _textCtrl,
            maxLines: 3,
            enabled: !_isAnalyzing,
            decoration: InputDecoration(
              labelText: loc.t('Describe the problem', 'مسئلہ بیان کریں'),
              hintText: loc.t(
                'e.g. AC chal raha hai lekin cooling nahi ho rahi, ya pani ka pipe leak hai...',
                'مثال: اے سی چل رہا ہے مگر ٹھنڈا نہیں کر رہا، یا پانی کا پائپ لیک ہے...',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),

          // Quick examples covering all 6 trades
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final sample in _sampleProblems)
                ActionChip(
                  label: Text(
                    isUrdu ? sample.ur : sample.en,
                    style: theme.textTheme.labelSmall,
                  ),
                  onPressed: _isAnalyzing
                      ? null
                      : () {
                          _textCtrl.text = isUrdu ? sample.ur : sample.en;
                          setState(() => _error = null);
                        },
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // 3. Optional Service Category Selector
          Text(
            loc.t(
              'Service category (optional)',
              'سروس کی قسم منتخب کریں (اختیاری)',
            ),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(loc.t('Auto-detect', 'خودکار انتخاب')),
                selected: _selectedCategory == null,
                onSelected: _isAnalyzing
                    ? null
                    : (_) => setState(() => _selectedCategory = null),
              ),
              for (final cat in ServiceCategory.values)
                ChoiceChip(
                  avatar: Icon(cat.icon, size: 16),
                  label: Text(isUrdu ? cat.urduLabel : cat.label),
                  selected: _selectedCategory == cat,
                  onSelected: _isAnalyzing
                      ? null
                      : (_) => setState(() => _selectedCategory = cat),
                ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // 4. Optional Attachments (Photos + Audio Clip)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isAnalyzing || _photos.length >= 3
                      ? null
                      : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined, size: 17),
                  label: Text(loc.t('Camera', 'کیمرہ')),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isAnalyzing || _photos.length >= 3
                      ? null
                      : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 17),
                  label: Text(loc.t('Gallery', 'گیلری')),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: loc.t('Record voice clip', 'آواز ریکارڈ کریں'),
                onPressed: _isAnalyzing ? null : _recordVoiceNote,
                icon: Icon(
                  _voiceNote != null
                      ? Icons.graphic_eq_rounded
                      : Icons.keyboard_voice_outlined,
                  color: _voiceNote != null ? sem.success : colors.primary,
                ),
              ),
            ],
          ),

          if (_voiceNote != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 16, color: sem.success),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    loc.t(
                      'Audio clip attached (${_voiceNote!.durationSec}s)',
                      'آواز کلپ منسلک ہے (${_voiceNote!.durationSec}s)',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: sem.success,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _voiceNote = null),
                  child: Text(loc.t('Remove', 'ہٹائیں')),
                ),
              ],
            ),
          ],

          if (_photos.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          _photos[index].bytes,
                          width: 88,
                          height: 76,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 3,
                        right: 3,
                        child: GestureDetector(
                          onTap: () => setState(() => _photos.removeAt(index)),
                          child: const CircleAvatar(
                            radius: 11,
                            backgroundColor: Colors.black54,
                            child: Icon(
                              Icons.close_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.md),
          AppButton(
            key: const ValueKey('diagnosis_analyze_btn'),
            label: _diagnosis == null
                ? loc.t('Analyze Problem', 'مسئلے کی تشخیص کریں')
                : loc.t('Re-analyze', 'دوبارہ تشخیص کریں'),
            icon: Icons.auto_awesome_rounded,
            isLoading: _isAnalyzing,
            onPressed: _isAnalyzing
                ? null
                : () => _runDiagnosis(resetFollowUps: true),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildResultCards(
    BuildContext context,
    AiDiagnosisModel diag,
    LocaleProvider loc,
    bool isUrdu,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;

    final safety = diag.safetyAlert;
    final causes = diag.localizedCauses(isUrdu);
    final safeChecks = diag.localizedSafeChecks(isUrdu);
    final proTasks = diag.localizedProTasks(isUrdu);
    final fallbackNotice = diag.localizedFallbackNotice(isUrdu);

    return [
      // 1. EMERGENCY SAFETY ALERT CARD (always top priority when dangerous)
      if (safety.isDangerous) ...[
        AppCard(
          key: const ValueKey('diagnosis_emergency_card'),
          borderRadius: 20,
          backgroundColor: sem.errorSurface,
          borderColor: sem.error,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: sem.error,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      safety.localizedTitle(isUrdu),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: sem.error,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                safety.localizedWarning(isUrdu),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: sem.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (safety.localizedSteps(isUrdu).isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  loc.t('Immediate safety steps:', 'فوری حفاظتی اقدامات:'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: sem.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                for (final step in safety.localizedSteps(isUrdu))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.shield_rounded,
                          size: 16,
                          color: sem.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            step,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (safety.emergencyNumbers.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final numStr in safety.emergencyNumbers)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: sem.error,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.call_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                numStr,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],

      // 2. HONEST FALLBACK / SOURCE NOTICE
      if (fallbackNotice != null) ...[
        Container(
          key: const ValueKey('diagnosis_fallback_banner'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: sem.infoSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sem.info.withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 18, color: sem.info),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  fallbackNotice,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: sem.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],

      // 2.5 GEMINI VISION IMAGE INSPECTION CARD (when a photo was uploaded)
      if (diag.hasVisionCard) ...[
        _buildVisionInspectionCard(context, diag, loc, isUrdu),
        const SizedBox(height: AppSpacing.md),
      ],

      // 3. INTERACTIVE FOLLOW-UP QUESTIONS CARD (when input was insufficient)
      if (diag.needsFollowUp &&
          diag.followUpQuestions.isNotEmpty &&
          !safety.isDangerous) ...[
        _buildFollowUpCard(context, diag.followUpQuestions.first, loc, isUrdu),
        const SizedBox(height: AppSpacing.md),
      ],

      // 4. MAIN SUMMARY + RECOMMENDED SERVICE CATEGORY CARD (NO price estimation box)
      AppCard(
        key: const ValueKey('diagnosis_summary_card'),
        borderRadius: 20,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.t('Preliminary Assessment', 'ابتدائی تشخیص'),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        diag.localizedTitle(isUrdu),
                        style: theme.textTheme.titleLarge,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: loc.t('Listen', 'سنیں'),
                  onPressed: () {
                    final spoken = isUrdu
                        ? diag.localizedSummary(true)
                        : diag.localizedSummary(false);
                    _voiceService.speak(
                      spoken,
                      locale: isUrdu ? VoiceLocale.urdu : VoiceLocale.english,
                    );
                  },
                  icon: const Icon(Icons.volume_up_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              diag.localizedSummary(isUrdu),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),

            // Recommended Professional Service Category (shown only when a valid trade matches)
            if (diag.hasSuggestedCategory)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? diag.category.tileFg.withValues(alpha: 0.16)
                      : diag.category.tileBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: diag.category.tileFg.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        diag.category.icon,
                        size: 22,
                        color: diag.category.tileFg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.t(
                              'Recommended Service Category',
                              'تجویز کردہ کاریگر / سروس',
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isUrdu
                                ? diag.category.urduLabel
                                : diag.category.label,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: diag.category.tileFg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Urdu brief helper when viewing in English
            if (!isUrdu && diag.urduBrief.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: sem.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        diag.urduBrief,
                        textDirection: TextDirection.rtl,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Listen in Urdu',
                      onPressed: () => _voiceService.speak(
                        diag.urduBrief,
                        locale: VoiceLocale.urdu,
                      ),
                      icon: Icon(
                        Icons.volume_up_outlined,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Preliminary guidance disclaimer
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: sem.surfaceSubtle,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: sem.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 16,
                    color: sem.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      diag.localizedDisclaimer(isUrdu),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: sem.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),

      // 5. POSSIBLE CAUSES CARD
      if (causes.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        _buildBulletCard(
          context,
          cardKey: const ValueKey('diagnosis_causes_card'),
          icon: Icons.help_outline_rounded,
          iconColor: colors.primary,
          badgeBg: sem.tealSurface,
          title: loc.t('Possible Causes', 'ممکنہ وجوہات'),
          subtitle: loc.t(
            'These are likely possibilities — an inspection confirms the exact fault.',
            'یہ ممکنہ وجوہات ہیں — اصل خرابی موقع پر معائنے سے معلوم ہوگی۔',
          ),
          items: causes,
        ),
      ],

      // 6. SAFE BASIC CHECKS CARD (hidden for emergency hazards)
      if (!safety.isDangerous && safeChecks.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        _buildBulletCard(
          context,
          cardKey: const ValueKey('diagnosis_safe_checks_card'),
          icon: Icons.check_circle_outline_rounded,
          iconColor: sem.success,
          badgeBg: sem.successSurface,
          title: loc.t(
            'Safe Basic Checks You Can Do',
            'محفوظ بنیادی چیک جو آپ خود کر سکتے ہیں',
          ),
          subtitle: loc.t(
            'Low-risk checks only — never open electrical panels or handle gas lines.',
            'صرف محفوظ جانچ — بجلی کا پینل یا گیس لائن خود ہرگز نہ کھولیں۔',
          ),
          items: safeChecks,
        ),
      ],

      // 7. PROFESSIONAL-ONLY TASKS CARD
      if (proTasks.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        _buildBulletCard(
          context,
          cardKey: const ValueKey('diagnosis_pro_tasks_card'),
          icon: Icons.engineering_rounded,
          iconColor: sem.warning,
          badgeBg: sem.warningSurface,
          title: loc.t(
            'Requires a Qualified Professional',
            'یہ کام صرف مستند کاریگر سے کروائیں',
          ),
          subtitle: loc.t(
            'Do not attempt these repairs yourself.',
            'یہ مرمت خود کرنے کی کوشش نہ کریں۔',
          ),
          items: proTasks,
        ),
      ],

      // 8. OPTIONAL AI FAIR PRICE ESTIMATION SECTION (only when a Kaarigar trade matched)
      if (diag.hasSuggestedCategory) ...[
        const SizedBox(height: AppSpacing.md),
        _buildFairPriceSection(context, loc, isUrdu),

        // 9. CONTINUE TO WORKER SEARCH / BOOKING CARD
        const SizedBox(height: AppSpacing.md),
        AppCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                loc.t('When do you need a technician?', 'آپ کو کاریگر کب چاہیے؟'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: BookingUrgency.values.map((u) {
                  final selected = _selectedUrgency == u;
                  return ChoiceChip(
                    label: Text(isUrdu ? u.urduLabel : u.label),
                    selected: selected,
                    selectedColor: colors.primary,
                    labelStyle: TextStyle(
                      color: selected ? colors.onPrimary : sem.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _selectedUrgency = u),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(
                key: const ValueKey('diagnosis_find_workers_btn'),
                label: loc.t(
                  'Find Recommended ${diag.category.label}s',
                  'تجویز کردہ ${diag.category.urduLabel} تلاش کریں',
                ),
                trailingIcon: Icons.arrow_forward_rounded,
                onPressed: _findMatchingWorkers,
              ),
            ],
          ),
        ),
      ],
    ];
  }

  Widget _buildVisionInspectionCard(
    BuildContext context,
    AiDiagnosisModel diag,
    LocaleProvider loc,
    bool isUrdu,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final clarification = diag.localizedClarification(isUrdu);
    final isWarning =
        diag.visionStatus == 'unrelated' ||
        diag.visionStatus == 'unclear' ||
        !diag.imageAnalyzed;

    final confidenceLabel = switch (diag.confidenceLevel) {
      'high' => loc.t('High confidence', 'زیادہ یقین'),
      'low' => loc.t('Low confidence', 'کم یقین'),
      _ => loc.t('Medium confidence', 'درمیانہ یقین'),
    };

    return AppCard(
      key: const ValueKey('diagnosis_vision_card'),
      borderRadius: 20,
      backgroundColor: isWarning ? sem.warningSurface : null,
      borderColor: isWarning ? sem.warning.withValues(alpha: 0.45) : null,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                diag.imageAnalyzed
                    ? Icons.image_search_rounded
                    : Icons.image_not_supported_outlined,
                size: 20,
                color: isWarning ? sem.warning : colors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loc.t('Image Inspection', 'تصویر کا معائنہ'),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isWarning
                      ? sem.warning.withValues(alpha: 0.15)
                      : sem.tealSurface,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Text(
                  confidenceLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isWarning ? sem.warning : colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (diag.detectedObject != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              '${loc.t('Detected Object', 'شناخت شدہ چیز')}: ${diag.detectedObject}',
              key: const ValueKey('diagnosis_detected_object'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (diag.visibleIssue != null) ...[
            const SizedBox(height: 4),
            Text(
              '${loc.t('Visible Issue', 'ظاہر خرابی')}: ${diag.visibleIssue}',
              key: const ValueKey('diagnosis_visible_issue'),
              style: theme.textTheme.bodyMedium,
            ),
          ] else if (diag.imageAnalyzed) ...[
            const SizedBox(height: 4),
            Text(
              loc.t(
                'Visible Issue: No physical damage clearly visible in this photo.',
                'ظاہر خرابی: اس تصویر میں کوئی واضح ظاہری نقصان نظر نہیں آیا۔',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: sem.textSecondary,
              ),
            ),
          ],
          if (clarification != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              clarification,
              key: const ValueKey('diagnosis_vision_clarification'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: sem.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _isAnalyzing
                  ? null
                  : () => _pickPhoto(ImageSource.gallery),
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: Text(
                loc.t('Upload Clearer Photo', 'واضح تصویر اپ لوڈ کریں'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFairPriceSection(
    BuildContext context,
    LocaleProvider loc,
    bool isUrdu,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          key: const ValueKey('price_estimate_request_card'),
          borderRadius: 20,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: sem.tealSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.calculate_outlined,
                      size: 19,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.t(
                            'AI Fair Price Estimation',
                            'مناسب قیمت کا ابتدائی اندازہ',
                          ),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          loc.t(
                            'Get a preliminary PKR range before booking a technician',
                            'بکنگ سے پہلے متوقع PKR قیمت کا اندازہ حاصل کریں',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: sem.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // City chips + Area input
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final city in const ['Islamabad', 'Rawalpindi'])
                    ChoiceChip(
                      label: Text(
                        city == 'Islamabad'
                            ? loc.t('Islamabad', 'اسلام آباد')
                            : loc.t('Rawalpindi', 'راولپنڈی'),
                      ),
                      selected: _selectedCity == city,
                      onSelected: _isEstimatingPrice
                          ? null
                          : (_) => setState(() => _selectedCity = city),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('price_area_input'),
                controller: _areaCtrl,
                enabled: !_isEstimatingPrice,
                decoration: InputDecoration(
                  isDense: true,
                  labelText: loc.t('Area / Sector (optional)', 'علاقہ / سیکٹر (اختیاری)'),
                  hintText: loc.t(
                    'e.g. G-10, F-8, Bahria Town, Saddar',
                    'مثال: G-10، F-8، بحریہ ٹاؤن، صدر',
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Complexity chips
              Text(
                loc.t('Job complexity (optional)', 'کام کی نوعیت (اختیاری)'),
                style: theme.textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: Text(loc.t('Auto', 'خودکار')),
                    selected: _selectedComplexity == null,
                    onSelected: _isEstimatingPrice
                        ? null
                        : (_) => setState(() => _selectedComplexity = null),
                  ),
                  ChoiceChip(
                    label: Text(loc.t('Simple', 'آسان')),
                    selected: _selectedComplexity == 'simple',
                    onSelected: _isEstimatingPrice
                        ? null
                        : (_) => setState(() => _selectedComplexity = 'simple'),
                  ),
                  ChoiceChip(
                    label: Text(loc.t('Standard', 'عام')),
                    selected: _selectedComplexity == 'standard',
                    onSelected: _isEstimatingPrice
                        ? null
                        : (_) => setState(() => _selectedComplexity = 'standard'),
                  ),
                  ChoiceChip(
                    label: Text(loc.t('Complex', 'پیچیدہ')),
                    selected: _selectedComplexity == 'complex',
                    onSelected: _isEstimatingPrice
                        ? null
                        : (_) => setState(() => _selectedComplexity = 'complex'),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: _customerProvidesMaterials,
                onChanged: _isEstimatingPrice
                    ? null
                    : (v) => setState(
                          () => _customerProvidesMaterials = v ?? false,
                        ),
                title: Text(
                  loc.t(
                    'I already have the spare parts / materials',
                    'پرزے یا سامان میرے پاس پہلے سے موجود ہے',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                key: const ValueKey('price_estimate_btn'),
                onPressed: _isEstimatingPrice
                    ? null
                    : () => _requestFairPriceEstimate(resetAnswers: true),
                icon: const Icon(Icons.payments_outlined, size: 18),
                label: Text(
                  _priceEstimate == null
                      ? loc.t('Get Fair Price Estimate', 'مناسب قیمت کا اندازہ حاصل کریں')
                      : loc.t('Recalculate Estimate', 'دوبارہ اندازہ لگائیں'),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_isEstimatingPrice || _priceError != null || _priceEstimate != null) ...[
          const SizedBox(height: AppSpacing.sm),
          EstimatedPriceCard(
            localeProvider: loc,
            estimate: _priceEstimate,
            isLoading: _isEstimatingPrice,
            error: _priceError,
            onRetry: () => _requestFairPriceEstimate(resetAnswers: false),
            onSubmitFollowUp: _handlePriceFollowUp,
          ),
        ],
      ],
    );
  }

  Widget _buildFollowUpCard(
    BuildContext context,
    DiagnosisFollowUpQuestion question,
    LocaleProvider loc,
    bool isUrdu,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final sem = context.semanticColors;
    final quickOptions = question.localizedQuickAnswers(isUrdu);

    return AppCard(
      key: const ValueKey('diagnosis_followup_card'),
      borderRadius: 20,
      backgroundColor: sem.warningSurface,
      borderColor: sem.warning.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.quiz_outlined, color: sem.warning, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loc.t(
                    'Quick Follow-up Question',
                    'مزید واضح تشخیص کے لیے ایک سوال',
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: sem.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            question.localizedQuestion(isUrdu),
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (quickOptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final opt in quickOptions)
                  ActionChip(
                    label: Text(opt, style: theme.textTheme.labelSmall),
                    onPressed:
                        _isAnalyzing ? null : () => _submitFollowUpAnswer(opt),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('diagnosis_followup_input'),
                  controller: _followUpCtrl,
                  enabled: !_isAnalyzing,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: loc.t(
                      'Type extra details...',
                      'مزید تفصیل یہاں لکھیں...',
                    ),
                  ),
                  onSubmitted: (_) => _submitFollowUpAnswer(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                key: const ValueKey('diagnosis_followup_submit'),
                onPressed: _isAnalyzing ? null : () => _submitFollowUpAnswer(),
                style: FilledButton.styleFrom(
                  backgroundColor: colors.primary,
                ),
                child: Text(loc.t('Refine', 'بہتر کریں')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBulletCard(
    BuildContext context, {
    required Key cardKey,
    required IconData icon,
    required Color iconColor,
    required Color badgeBg,
    required String title,
    required String subtitle,
    required List<String> items,
  }) {
    final theme = Theme.of(context);
    final sem = context.semanticColors;

    return AppCard(
      key: cardKey,
      borderRadius: 20,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: sem.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: iconColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(item, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
