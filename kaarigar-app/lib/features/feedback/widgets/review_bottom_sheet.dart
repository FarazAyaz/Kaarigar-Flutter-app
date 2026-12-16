import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../../chat/widgets/voice_record_sheet.dart';
import '../providers/feedback_provider.dart';

/// M7 & CM8 — Review Form with overall 5-star rating, 4 aspect ratings
/// (Quality, On time, Fair price, Behaviour), quick tags, optional voice review,
/// comment field, and CM8 confirmation state.
class ReviewFormSheetContent extends StatefulWidget {
  const ReviewFormSheetContent({
    super.key,
    required this.bookingId,
    required this.workerName,
  });

  final String bookingId;
  final String workerName;

  @override
  State<ReviewFormSheetContent> createState() => _ReviewFormSheetContentState();
}

class _ReviewFormSheetContentState extends State<ReviewFormSheetContent> {
  final _formKey = GlobalKey<FormState>();
  final _commentController = TextEditingController();
  final Set<String> _selectedTags = {};
  int _rating = 5;
  int _quality = 5;
  int _punctuality = 5;
  int _fairPrice = 5;
  int _behaviour = 5;
  RecordedVoiceNote? _voiceNote;

  static const _ratingLabels = {
    1: ('Poor', 'ناقص'),
    2: ('Fair', 'ٹھیک'),
    3: ('Good', 'اچھا'),
    4: ('Very Good', 'بہت اچھا'),
    5: ('Excellent', 'شاندار'),
  };

  static const _quickTags = [
    ('On time', 'وقت کی پابندی'),
    ('Clean work', 'صاف کام'),
    ('Explained the problem', 'مسئلہ واضح کیا'),
    ('Polite', 'شائستہ رویہ'),
    ('Fair price', 'مناسب قیمت'),
    ('Brought own tools', 'اپنے اوزار لائے'),
  ];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _toggleTag(String tag) {
    setState(() {
      if (_selectedTags.contains(tag)) {
        _selectedTags.remove(tag);
      } else {
        _selectedTags.add(tag);
        final current = _commentController.text.trim();
        if (!current.toLowerCase().contains(tag.toLowerCase())) {
          _commentController.text =
              current.isEmpty ? '$tag.' : '$current $tag.';
        }
      }
    });
  }

  Future<void> _recordVoiceReview() async {
    final recorded = await VoiceRecordSheet.show(context);
    if (recorded != null && mounted) {
      setState(() => _voiceNote = recorded);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<FeedbackProvider>();
    final ok = await provider.submitReview(
      bookingId: widget.bookingId,
      rating: _rating,
      comment: _commentController.text,
      qualityRating: _quality,
      punctualityRating: _punctuality,
      priceRating: _fairPrice,
      behaviourRating: _behaviour,
      tags: _selectedTags.toList(),
      voiceBytes: _voiceNote?.bytes,
      voiceFileName: _voiceNote?.fileName,
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final feedback = context.watch<FeedbackProvider>();
    final initials = widget.workerName.isNotEmpty
        ? widget.workerName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((e) => e[0].toUpperCase())
            .join()
        : 'K';

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InlineErrorBanner(
            message: feedback.actionError,
            onDismiss: feedback.clearActionError,
          ),
          // M7 Centered Avatar & 5-Star Rating Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: semantic.tealSurface,
              borderRadius: AppSpacing.borderRadiusLg,
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.16),
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: semantic.surfaceElevated,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.25),
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initials,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  isUrdu
                      ? '${widget.workerName} کا کام کیسا رہا؟'
                      : 'How was ${widget.workerName}\'s work?',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                RatingStars(
                  rating: _rating.toDouble(),
                  starSize: 36,
                  showNumeric: false,
                  onRatingChanged: feedback.isSubmitting
                      ? null
                      : (val) => setState(() => _rating = val),
                ),
                const SizedBox(height: 4),
                Text(
                  '$_rating / 5 · ${isUrdu ? (_ratingLabels[_rating]?.$2 ?? '') : (_ratingLabels[_rating]?.$1 ?? '')}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.accentDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // M7 4 Aspect Ratings
          Text(
            isUrdu ? 'پہلو کے لحاظ سے درجہ بندی' : 'Rate by aspect',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          _AspectRow(
            label: isUrdu ? 'معیار' : 'Quality',
            value: _quality,
            onChanged: feedback.isSubmitting
                ? null
                : (v) => setState(() => _quality = v),
          ),
          _AspectRow(
            label: isUrdu ? 'وقت کی پابندی' : 'On time',
            value: _punctuality,
            onChanged: feedback.isSubmitting
                ? null
                : (v) => setState(() => _punctuality = v),
          ),
          _AspectRow(
            label: isUrdu ? 'مناسب قیمت' : 'Fair price',
            value: _fairPrice,
            onChanged: feedback.isSubmitting
                ? null
                : (v) => setState(() => _fairPrice = v),
          ),
          _AspectRow(
            label: isUrdu ? 'رویہ' : 'Behaviour',
            value: _behaviour,
            onChanged: feedback.isSubmitting
                ? null
                : (v) => setState(() => _behaviour = v),
          ),
          const SizedBox(height: AppSpacing.sm),
          // M7 Quick Tag Chips ("What stood out?")
          Text(
            isUrdu ? 'سب سے اچھی بات کیا تھی؟' : 'What stood out?',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: _quickTags.map((tag) {
              final selected = _selectedTags.contains(tag.$1);
              return FilterChip(
                label: Text(isUrdu ? tag.$2 : tag.$1),
                selected: selected,
                selectedColor: colors.primary,
                checkmarkColor: colors.onPrimary,
                labelStyle: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? colors.onPrimary : semantic.textPrimary,
                ),
                side: BorderSide(
                  color: selected ? colors.primary : semantic.border,
                ),
                onSelected:
                    feedback.isSubmitting ? null : (_) => _toggleTag(tag.$1),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: feedback.isSubmitting ? null : _recordVoiceReview,
            icon: Icon(
              _voiceNote != null
                  ? Icons.check_circle_rounded
                  : Icons.mic_none_rounded,
              color: _voiceNote != null ? semantic.success : null,
            ),
            label: Text(
              _voiceNote != null
                  ? (isUrdu
                      ? 'وائس ریویو منسلک (${_voiceNote!.durationSec}s) — دوبارہ ریکارڈ کریں'
                      : 'Voice review attached (${_voiceNote!.durationSec}s) — tap to re-record')
                  : (isUrdu
                      ? 'وائس ریویو شامل کریں (اردو / انگلش)'
                      : 'Add optional voice review (Urdu / English)'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: isUrdu ? 'آپ کا ریویو' : 'Your Review',
            hint: isUrdu
                ? 'وقت کی پابندی، صفائی اور کام کے معیار کے بارے میں لکھیں...'
                : 'Share punctuality, cleanliness, and quality of work...',
            controller: _commentController,
            maxLines: 3,
            enabled: !feedback.isSubmitting,
            validator: (v) {
              if (v == null || v.trim().length < 5) {
                return context.trRead(
                  'Please write at least 5 characters',
                  'براہ کرم کم از کم 5 حروف لکھیں',
                );
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: isUrdu ? 'ریویو جمع کروائیں' : 'Submit Review',
            icon: Icons.check_rounded,
            isLoading: feedback.isSubmitting,
            onPressed: feedback.isSubmitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _AspectRow extends StatelessWidget {
  const _AspectRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: List.generate(5, (i) {
                final star = i + 1;
                return InkWell(
                  onTap: onChanged == null ? null : () => onChanged!(star),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Icon(
                      star <= value
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      size: 22,
                      color: AppColors.accent,
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
