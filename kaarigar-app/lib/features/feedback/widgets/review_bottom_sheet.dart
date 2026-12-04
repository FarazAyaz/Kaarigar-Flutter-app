import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../providers/feedback_provider.dart';

/// M7-style Review Form with big 5-star rating, quick tag chips that append to comment,
/// comment field, and Navy Submit Review button.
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

  static const _ratingLabels = {
    1: 'Poor',
    2: 'Fair',
    3: 'Good',
    4: 'Very Good',
    5: 'Excellent',
  };

  static const _quickTags = [
    'On time',
    'Clean work',
    'Explained the problem',
    'Polite',
    'Fair price',
    'Brought own tools',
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

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<FeedbackProvider>();
    final ok = await provider.submitReview(
      bookingId: widget.bookingId,
      rating: _rating,
      comment: _commentController.text,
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
              color: semantic.creamCard,
              borderRadius: AppSpacing.borderRadiusLg,
              border: Border.all(color: semantic.border),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.avatarBg,
                  child: Text(
                    initials,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppColors.avatarText,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'How was ${widget.workerName}\'s work?',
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
                  '$_rating / 5 · ${_ratingLabels[_rating] ?? ''}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.accentDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // M7 Quick Tag Chips ("What stood out?")
          Text('What stood out?', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: _quickTags.map((tag) {
              final selected = _selectedTags.contains(tag);
              return FilterChip(
                label: Text(tag),
                selected: selected,
                selectedColor: colors.primary,
                checkmarkColor: colors.onPrimary,
                labelStyle: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? colors.onPrimary : semantic.textPrimary,
                ),
                side: BorderSide(
                  color: selected ? colors.primary : semantic.border,
                ),
                onSelected: feedback.isSubmitting ? null : (_) => _toggleTag(tag),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Your Review',
            hint: 'Share punctuality, cleanliness, and quality of work...',
            controller: _commentController,
            maxLines: 3,
            enabled: !feedback.isSubmitting,
            validator: (v) {
              if (v == null || v.trim().length < 5) {
                return 'Please write at least 5 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Submit Review',
            icon: Icons.check_rounded,
            isLoading: feedback.isSubmitting,
            onPressed: feedback.isSubmitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}
