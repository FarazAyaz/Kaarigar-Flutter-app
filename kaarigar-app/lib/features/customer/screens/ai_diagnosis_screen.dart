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

/// M2 & CM2 — AI Diagnosis screen (text, up to 3 photos, or voice note ->
/// trade match, confidence bar, grounded PKR fair price range, urgency pills).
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
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickPhoto(ImageSource.gallery));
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
        _error = 'Please describe the problem, add a photo, or record a voice note.';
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
    final sem = context.semanticColors;
    final loc = context.watch<LocaleProvider>();
    final isUrdu = loc.isUrdu;

    return Scaffold(
      appBar: AppBar(
        title: Text(isUrdu ? 'AI تشخیص' : 'AI Problem Diagnosis'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screenPadding),
        children: [
          // Header badge
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.aiPink,
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      size: 14,
                      color: AppColors.aiPinkInk,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isUrdu ? 'AI تشخیص اور مناسب قیمت' : 'AI Diagnosis & Fair Price',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.aiPinkInk,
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
                    'Tell us or snap a photo of what is broken',
                    'خرابی کے بارے میں لکھیں، بولیں یا تصویر کھینچیں',
                  )
                : loc.t('Here is what we think is wrong', 'ہماری AI تشخیص'),
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.md),

          // Input card (always editable)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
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
                const SizedBox(height: AppSpacing.sm),
                // Quick example chips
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
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isAnalyzing || _photos.length >= 3
                            ? null
                            : () => _pickPhoto(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: Text(loc.t('Camera', 'کیمرہ')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isAnalyzing || _photos.length >= 3
                            ? null
                            : () => _pickPhoto(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: Text(loc.t('Gallery', 'گیلری')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isAnalyzing ? null : _recordVoice,
                        icon: Icon(
                          _voiceNote != null
                              ? Icons.check_circle_rounded
                              : Icons.mic_none_rounded,
                          size: 18,
                          color: _voiceNote != null ? sem.success : null,
                        ),
                        label: Text(
                          _voiceNote != null
                              ? '${_voiceNote!.durationSec}s'
                              : loc.t('Voice', 'آواز'),
                        ),
                      ),
                    ),
                  ],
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
                              borderRadius: AppSpacing.borderRadiusSm,
                              child: Image.memory(
                                _photos[index].bytes,
                                width: 88,
                                height: 76,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 2,
                              right: 2,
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
                      ? loc.t('Diagnose Problem', 'مسئلہ چیک کریں')
                      : loc.t('Re-analyse', 'دوبارہ چیک کریں'),
                  icon: Icons.auto_awesome_rounded,
                  isLoading: _isAnalyzing,
                  onPressed: _isAnalyzing ? null : _runDiagnosis,
                ),
              ],
            ),
          ),

          // CM2 Analysing State
          if (_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              backgroundColor: AppColors.aiPink,
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const CircularProgressIndicator(color: AppColors.aiPinkInk),
                  const SizedBox(height: 14),
                  Text(
                    loc.t(
                      'Analysing your issue & estimating fair PKR range...',
                      'مسئلے کی جانچ اور مناسب قیمت کا اندازہ لگایا جا رہا ہے...',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: AppColors.aiPinkInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],

          // M2 Result Card
          if (_diagnosis != null && !_isAnalyzing) ...[
            const SizedBox(height: AppSpacing.lg),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        'LIKELY ISSUE',
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 0.8,
                          color: sem.textMuted,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.aiPink,
                          borderRadius: AppSpacing.borderRadiusPill,
                        ),
                        child: Text(
                          '${(_diagnosis!.confidence * 100).round()}% confident',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.aiPinkInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _diagnosis!.issueTitle,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: AppSpacing.borderRadiusPill,
                    child: LinearProgressIndicator(
                      value: _diagnosis!.confidence.clamp(0.1, 1.0),
                      minHeight: 7,
                      backgroundColor: AppColors.aiPink,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.aiPinkInk,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _diagnosis!.explanation,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // Trade + Fair Price cards side by side
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _diagnosis!.category.tileBg,
                            borderRadius: AppSpacing.borderRadiusMd,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.t('You need', 'مطلوبہ کاریگر'),
                                style: theme.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 4),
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
                                      style: theme.textTheme.titleSmall?.copyWith(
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
                            color: sem.lavenderSurface,
                            borderRadius: AppSpacing.borderRadiusMd,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                loc.t('Fair price nearby', 'مناسب قیمت'),
                                style: theme.textTheme.labelSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Rs ${_numFmt.format(_diagnosis!.priceMin)} – ${_numFmt.format(_diagnosis!.priceMax)}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: AppColors.primary,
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

                  // What the worker hears (Urdu brief + Listen TTS)
                  if (_diagnosis!.urduBrief.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: sem.creamCard,
                        borderRadius: AppSpacing.borderRadiusMd,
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
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.volume_up_rounded),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],

                  // Urgency pills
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
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : sem.textPrimary,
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
                      'See available ${_diagnosis!.category.label}s',
                      'دستیاب ${_diagnosis!.category.urduLabel} دیکھیں',
                    ),
                    icon: Icons.arrow_forward_rounded,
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
