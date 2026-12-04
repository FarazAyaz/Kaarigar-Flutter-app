import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../providers/feedback_provider.dart';

class ComplaintFormSheetContent extends StatefulWidget {
  const ComplaintFormSheetContent({
    super.key,
    required this.workerId,
    required this.workerName,
  });

  final String workerId;
  final String workerName;

  @override
  State<ComplaintFormSheetContent> createState() =>
      _ComplaintFormSheetContentState();
}

class _ComplaintFormSheetContentState extends State<ComplaintFormSheetContent> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  String _selectedReason = _reasons.first;

  static const _reasons = [
    'Late / No-Show',
    'Poor Work Quality',
    'Overcharging',
    'Unprofessional Conduct',
    'Incomplete Job',
    'Other',
  ];

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<FeedbackProvider>();
    final fullDescription =
        '[$_selectedReason] ${_descriptionController.text.trim()}';

    final ok = await provider.submitComplaint(
      workerId: widget.workerId,
      description: fullDescription,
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

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InlineErrorBanner(
            message: feedback.actionError,
            onDismiss: feedback.clearActionError,
          ),
          Text('Select Reason', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: _reasons.map((reason) {
              final selected = _selectedReason == reason;
              return ChoiceChip(
                label: Text(reason),
                selected: selected,
                selectedColor: semantic.errorSurface,
                labelStyle: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? semantic.error : semantic.textPrimary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
                side: BorderSide(
                  color: selected ? semantic.error : semantic.border,
                ),
                onSelected: feedback.isSubmitting
                    ? null
                    : (_) => setState(() => _selectedReason = reason),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Describe What Happened',
            hint:
                'Provide details so our admin team can investigate and resolve the issue...',
            controller: _descriptionController,
            maxLines: 4,
            enabled: !feedback.isSubmitting,
            validator: (v) {
              if (v == null || v.trim().length < 10) {
                return 'Please provide at least 10 characters of detail';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Submit Complaint',
            icon: Icons.report_outlined,
            isLoading: feedback.isSubmitting,
            onPressed: feedback.isSubmitting ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Complaints are reviewed directly by Kaarigar admins for ${widget.workerName}.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
