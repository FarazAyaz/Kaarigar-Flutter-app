import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../models/booking_model.dart';

class BookingCard extends StatelessWidget {
  const BookingCard({
    super.key,
    required this.booking,
    required this.isWorkerView,
    this.isUpdating = false,
    this.onAccept,
    this.onDecline,
    this.onComplete,
    this.trailingAction,
  });

  final BookingModel booking;
  final bool isWorkerView;
  final bool isUpdating;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final VoidCallback? onComplete;
  final Widget? trailingAction;

  static final _dateFormat = DateFormat('EEE, dd MMM yyyy · hh:mm a');
  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    final counterpartName =
        isWorkerView ? booking.customerName : booking.workerName;
    final counterpartPhone =
        isWorkerView ? booking.customerPhone : booking.workerPhone;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: semantic.tealSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.14),
                  ),
                ),
                child: Icon(
                  booking.category.icon,
                  color: colors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            counterpartName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (!isWorkerView && booking.isWorkerVerified) ...[
                          const SizedBox(width: 6),
                          const VerifiedBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isWorkerView
                          ? (isUrdu
                              ? '${booking.category.urduLabel} درخواست · #KRG${booking.id.length >= 4 ? booking.id.substring(booking.id.length - 4).toUpperCase() : booking.id.toUpperCase()}'
                              : '${booking.category.label} Request · #KRG${booking.id.length >= 4 ? booking.id.substring(booking.id.length - 4).toUpperCase() : booking.id.toUpperCase()}')
                          : '${booking.category.localizedLabel(isUrdu)} · ${booking.workerArea} · PKR ${_rateFormat.format(booking.workerRate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              StatusPill(status: booking.status),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            booking.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: semantic.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _MetaRow(
            icon: Icons.event_outlined,
            text: _dateFormat.format(booking.scheduledDate.toLocal()),
          ),
          const SizedBox(height: 4),
          _MetaRow(
            icon: Icons.location_on_outlined,
            text: booking.address,
          ),
          if (counterpartPhone.isNotEmpty) ...[
            const SizedBox(height: 4),
            _MetaRow(
              icon: Icons.phone_outlined,
              text: counterpartPhone,
            ),
          ],
          if (isWorkerView &&
              (booking.status == BookingStatus.pending ||
                  booking.status == BookingStatus.accepted)) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(color: semantic.border, height: 1),
            const SizedBox(height: AppSpacing.sm),
            if (booking.status == BookingStatus.pending)
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: isUrdu ? 'انکار کریں' : 'Decline',
                      icon: Icons.close_rounded,
                      variant: AppButtonVariant.danger,
                      size: AppButtonSize.medium,
                      isLoading: isUpdating,
                      onPressed: isUpdating ? null : onDecline,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: isUrdu ? 'قبول کریں' : 'Accept',
                      icon: Icons.check_rounded,
                      size: AppButtonSize.medium,
                      isLoading: isUpdating,
                      onPressed: isUpdating ? null : onAccept,
                    ),
                  ),
                ],
              )
            else if (booking.status == BookingStatus.accepted)
              AppButton(
                label: isUrdu ? 'مکمل نشان زد کریں' : 'Mark Complete',
                icon: Icons.task_alt_rounded,
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                isLoading: isUpdating,
                onPressed: isUpdating ? null : onComplete,
              ),
          ],
          if (trailingAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            Divider(color: semantic.border, height: 1),
            const SizedBox(height: AppSpacing.sm),
            trailingAction!,
          ],
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: semantic.textSecondary),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: semantic.textSecondary,
                ),
          ),
        ),
      ],
    );
  }
}
