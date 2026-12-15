import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../chat/widgets/voice_record_sheet.dart';
import '../../voice_agent/models/voice_intent_model.dart';
import '../../voice_agent/services/voice_service.dart';
import '../data/customer_repository.dart';
import '../models/public_worker_model.dart';
import '../providers/customer_provider.dart';

/// Redesigned AI Problem Diagnosis & Result screen matching the reference Deep Teal design.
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
  final ImagePicker _picker = ImagePicker();
  final List<({Uint8List bytes, String fileName})> _photos = [];
  RecordedVoiceNote? _voiceNote;
  AiDiagnosisModel? _diagnosis;
  BookingUrgency _selectedUrgency = BookingUrgency.now;
  bool _isAnalyzing = false;
  String? _error;

  static final _numFmt = NumberFormat('#,##0');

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
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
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

  Future<void> _recordVoice() async {
    final loc = context.read<LocaleProvider>();
    final note = await VoiceRecordSheet.show(context, isUrdu: loc.isUrdu);
    if (note == null || !mounted) return;
    setState(() {
      _voiceNote = note;
      _error = null;
    });
  }

  Future<void> _runDiagnosis() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty && _photos.isEmpty && _voiceNote == null) {
      setState(() {
        _error =
            'Please describe the problem, add a photo, or record a voice note.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    HapticFeedback.mediumImpact();
    setState(() {
      _isAnalyzing = true;
      _error = null;
    });

    try {
      final repo = context.read<CustomerRepository>();
      final locale = context.read<LocaleProvider>().isUrdu ? 'ur' : 'en';
      final result = await repo.diagnoseProblem(
        text: text,
        photos: _photos,
        audioBytes: _voiceNote?.bytes,
        audioFileName: _voiceNote?.fileName,
        locale: locale,
      );
      if (!mounted) return;
      setState(() {
        _diagnosis = result;
        _selectedUrgency = result.urgencySuggestion;
        _isAnalyzing = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isAnalyzing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not complete diagnosis. Please try again.';
        _isAnalyzing = false;
      });
    }
  }

  void _findMatchingWorkers() {
    final diag = _diagnosis;
    if (diag == null) return;
    final customerProvider = context.read<CustomerProvider>();
    customerProvider.setActiveDiagnosis(
      AiDiagnosisModel(
        issueTitle: diag.issueTitle,
        explanation: diag.explanation,
        urduBrief: diag.urduBrief,
        confidence: diag.confidence,
        category: diag.category,
        urgencySuggestion: _selectedUrgency,
        priceMin: diag.priceMin,
        priceMax: diag.priceMax,
        source: diag.source,
        transcript: diag.transcript ?? _textCtrl.text.trim(),
        photoUrls: diag.photoUrls,
      ),
    );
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
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(isUrdu ? 'AI تشخیص' : 'AI Diagnosis'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          Row(
            children: [
              Container(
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
                    Text(
                      isUrdu
                          ? 'AI تشخیص اور مناسب قیمت'
                          : 'AI Diagnosis & Fair Price',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _diagnosis == null
                ? loc.t(
                    'Describe your problem or upload a photo',
                    'خرابی کے بارے میں لکھیں، بولیں یا تصویر اپلوڈ کریں',
                  )
                : loc.t('Diagnosis Result', 'AI تشخیص کا نتیجہ'),
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.md),

          // Input Card: Photo Upload Box + Circular Voice Mic + Text Description
          AppCard(
            borderRadius: 20,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Photo upload container matching reference
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: sem.surfaceSubtle,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: sem.tealSurface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.camera_alt_rounded,
                          color: colors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        loc.t(
                          'Upload Photo or Take Photo',
                          'تصویر اپلوڈ کریں یا کیمرے سے کھینچیں',
                        ),
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        loc.t(
                          'Up to 3 clear photos of the issue',
                          'زیادہ سے زیادہ 3 واضح تصاویر',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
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
                              icon:
                                  const Icon(Icons.photo_library_outlined, size: 17),
                              label: Text(loc.t('Gallery', 'گیلری')),
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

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
                                onTap: () =>
                                    setState(() => _photos.removeAt(index)),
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

                // Voice Input circular action row
                InkWell(
                  onTap: _isAnalyzing ? null : _recordVoice,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: _voiceNote != null
                          ? sem.successSurface
                          : sem.tealSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: (_voiceNote != null ? sem.success : colors.primary)
                            .withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _voiceNote != null
                                ? sem.success
                                : colors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _voiceNote != null
                                ? Icons.check_rounded
                                : Icons.mic_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _voiceNote != null
                                    ? loc.t(
                                        'Voice note attached (${_voiceNote!.durationSec}s)',
                                        'آواز منسلک ہے (${_voiceNote!.durationSec}s)',
                                      )
                                    : loc.t(
                                        'Or use voice input',
                                        'یا آواز میں بیان کریں',
                                      ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: _voiceNote != null
                                      ? sem.success
                                      : colors.primary,
                                ),
                              ),
                              Text(
                                loc.t(
                                  'Speak in English or Urdu — transcribed automatically',
                                  'اردو یا انگلش میں بولیں',
                                ),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _textCtrl,
                  maxLines: 3,
                  enabled: !_isAnalyzing,
                  decoration: InputDecoration(
                    hintText: loc.t(
                      'e.g. AC chal raha hai lekin thandi hawa nahi aa rahi, ya kitchen ka nalka leak hai...',
                      'مثال: اے سی ٹھنڈا نہیں کر رہا یا نلکا لیک ہو رہا ہے...',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs + 2),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final sample in const [
                      'AC thanda nahi kar raha',
                      'Ceiling fan noise & slow',
                      'Kitchen tap leaking',
                      'Car battery dead',
                    ])
                      ActionChip(
                        label: Text(sample, style: theme.textTheme.labelSmall),
                        onPressed: _isAnalyzing
                            ? null
                            : () {
                                _textCtrl.text = sample;
                                setState(() {});
                              },
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(color: sem.error),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: _diagnosis == null
                      ? loc.t('Analyze with AI', 'AI سے تشخیص کریں')
                      : loc.t('Re-analyse', 'دوبارہ چیک کریں'),
                  icon: Icons.auto_awesome_rounded,
                  isLoading: _isAnalyzing,
                  onPressed: _isAnalyzing ? null : _runDiagnosis,
                ),
              ],
            ),
          ),

          // Analysing state card
          if (_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              backgroundColor: sem.tealSurface,
              borderColor: colors.primary.withValues(alpha: 0.3),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  CircularProgressIndicator(color: colors.primary),
                  const SizedBox(height: 14),
                  Text(
                    loc.t(
                      'Analysing your issue & estimating fair PKR range...',
                      'مسئلے کی جانچ اور مناسب قیمت کا اندازہ لگایا جا رہا ہے...',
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

          // Diagnosis Result Card matching reference Diagnosis Result screen
          if (_diagnosis != null && !_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              borderRadius: 22,
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: sem.successSurface,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle_rounded,
                        size: 36,
                        color: sem.success,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: sem.tealSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        'Confidence: ${(_diagnosis!.confidence * 100).round()}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _diagnosis!.issueTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppSpacing.borderRadiusPill,
                    child: LinearProgressIndicator(
                      value: _diagnosis!.confidence.clamp(0.1, 1.0),
                      minHeight: 7,
                      backgroundColor: sem.surfaceSubtle,
                      valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _diagnosis!.explanation,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Trade + Estimated Fair Price side by side
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? _diagnosis!.category.tileFg
                                    .withValues(alpha: 0.16)
                                : _diagnosis!.category.tileBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.t('Recommended Trade', 'مطلوبہ کاریگر'),
                                style: theme.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Icon(
                                    _diagnosis!.category.icon,
                                    size: 18,
                                    color: _diagnosis!.category.tileFg,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      isUrdu
                                          ? _diagnosis!.category.urduLabel
                                          : _diagnosis!.category.label,
                                      style:
                                          theme.textTheme.titleSmall?.copyWith(
                                        color: _diagnosis!.category.tileFg,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: sem.tealSurface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.t('Estimated Cost', 'مناسب قیمت'),
                                style: theme.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'PKR ${_numFmt.format(_diagnosis!.priceMin)} – ${_numFmt.format(_diagnosis!.priceMax)}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),

                  if (_diagnosis!.urduBrief.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sem.surfaceSubtle,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: sem.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  loc.t(
                                    'Worker summary (Urdu)',
                                    'کاریگر کے لیے اردو خلاصہ',
                                  ),
                                  style: theme.textTheme.labelSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _diagnosis!.urduBrief,
                                  textDirection: TextDirection.rtl,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          IconButton.filled(
                            tooltip: 'Listen',
                            onPressed: () {
                              context.read<VoiceService>().speak(
                                    _diagnosis!.urduBrief,
                                    locale: VoiceLocale.urdu,
                                  );
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                            ),
                            icon: const Icon(Icons.volume_up_rounded),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  Text(
                    loc.t('When do you need help?', 'آپ کو مدد کب چاہیے؟'),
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
                        onSelected: (_) =>
                            setState(() => _selectedUrgency = u),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  AppButton(
                    label: loc.t(
                      'Find ${_diagnosis!.category.label}s',
                      'دستیاب ${_diagnosis!.category.urduLabel} دیکھیں',
                    ),
                    trailingIcon: Icons.arrow_forward_rounded,
                    onPressed: _findMatchingWorkers,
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
