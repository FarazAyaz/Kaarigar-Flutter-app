import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/public_worker_model.dart';

enum _BookingGateChoice { signIn, register }

/// Central authentication gate for all customer booking entry points.
///
/// - Authenticated customer -> navigates straight to [BookingFormScreen].
/// - Authenticated worker/admin -> blocks customer booking with a clear notice.
/// - Guest -> shows a friendly "Sign in to continue booking." prompt with
///   Sign In / Create Account options, remembers the selected worker, and
///   resumes the same worker's booking screen after customer authentication.
Future<void> handleBookWorkerTap(
  BuildContext context, {
  required String workerId,
  PublicWorkerModel? worker,
}) async {
  final auth = context.read<AuthProvider>();

  // 1. Already logged in as a customer -> proceed directly to booking form.
  if (auth.isAuthenticated && auth.role == UserRole.customer) {
    await Navigator.of(context).pushNamed(
      '/customer/workers/$workerId/book',
      arguments: worker,
    );
    return;
  }

  // 2. Worker and Admin accounts cannot create customer bookings.
  if (auth.isAuthenticated && auth.role != UserRole.customer) {
    showAppSnackBar(
      context,
      message: context.trRead(
        'Only customer accounts can book a technician.',
        'صرف کسٹمر اکاؤنٹ سے کاریگر بک کیا جا سکتا ہے۔',
      ),
      type: AppSnackBarType.info,
    );
    return;
  }

  // 3. Guest user -> show friendly bilingual authentication prompt.
  final isUrdu = context.readIsUrdu;
  final choice = await showAppBottomSheet<_BookingGateChoice>(
    context,
    title: isUrdu
        ? 'بکنگ جاری رکھنے کے لیے سائن ان کریں۔'
        : 'Sign in to continue booking.',
    subtitle: isUrdu
        ? 'سائن ان یا اکاؤنٹ بنانے کے بعد آپ خودکار طور پر اسی کاریگر کی بکنگ اسکرین پر واپس آ جائیں گے۔'
        : 'After signing in or creating an account, you will return directly to this booking.',
    child: _BookingAuthPromptBody(
      worker: worker,
      isUrdu: isUrdu,
    ),
  );

  if (choice == null || !context.mounted) return;

  // Save the intended worker so AppRouter resumes this exact booking after customer auth.
  auth.setPendingBooking(
    PendingBookingIntent(
      workerId: workerId,
      workerName: worker?.name,
      worker: worker,
    ),
  );

  if (choice == _BookingGateChoice.signIn) {
    await Navigator.of(context).pushNamed(AppRoutes.login);
  } else {
    await Navigator.of(context).pushNamed(
      '${AppRoutes.register}?role=${UserRole.customer.apiValue}',
      arguments: UserRole.customer,
    );
  }

  // If the guest backed out to this screen without signing in, clear the stored intent.
  if (context.mounted &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      !auth.isAuthenticated) {
    auth.clearPendingBooking();
  }
}

/// Shows a friendly Sign In / Create Account prompt when a guest tries to access Chat.
Future<void> showChatAuthPrompt(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  if (auth.isAuthenticated) return;

  final isUrdu = context.readIsUrdu;
  final choice = await showAppBottomSheet<_BookingGateChoice>(
    context,
    title: isUrdu
        ? 'پیغامات دیکھنے کے لیے سائن ان کریں۔'
        : 'Sign in to access chat.',
    subtitle: isUrdu
        ? 'اپنے بک کیے گئے کاریگروں سے نجی گفتگو کے لیے سائن ان کریں یا اکاؤنٹ بنائیں۔'
        : 'Sign in or create an account to view your private booking conversations.',
    child: _BookingAuthPromptBody(
      worker: null,
      isUrdu: isUrdu,
      signInKey: const ValueKey('chat_gate_sign_in_btn'),
      registerKey: const ValueKey('chat_gate_register_btn'),
      cancelKey: const ValueKey('chat_gate_cancel_btn'),
    ),
  );

  if (choice == null || !context.mounted) return;

  // Clear any stale booking intent before opening general Sign In / Register.
  auth.clearPendingBooking();

  if (choice == _BookingGateChoice.signIn) {
    await Navigator.of(context).pushNamed(AppRoutes.login);
  } else {
    await Navigator.of(context).pushNamed(
      '${AppRoutes.register}?role=${UserRole.customer.apiValue}',
      arguments: UserRole.customer,
    );
  }
}

/// Shows a friendly Sign In / Create Account prompt when a guest taps Voice Booking.
Future<void> showVoiceBookingAuthPrompt(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  if (auth.isAuthenticated) return;

  final isUrdu = context.readIsUrdu;
  final choice = await showAppBottomSheet<_BookingGateChoice>(
    context,
    title: isUrdu
        ? 'وائس بکنگ استعمال کرنے کے لیے سائن ان کریں۔'
        : 'Sign in to use Voice Booking.',
    subtitle: isUrdu
        ? 'آواز کے ذریعے تصدیق شدہ کاریگر بک کرنے کے لیے سائن ان کریں یا نیا کسٹمر اکاؤنٹ بنائیں۔'
        : 'Sign in or create a customer account to book verified technicians with your voice.',
    child: _BookingAuthPromptBody(
      worker: null,
      isUrdu: isUrdu,
      signInKey: const ValueKey('voice_gate_sign_in_btn'),
      registerKey: const ValueKey('voice_gate_register_btn'),
      cancelKey: const ValueKey('voice_gate_cancel_btn'),
    ),
  );

  if (choice == null || !context.mounted) return;

  auth.clearPendingBooking();

  if (choice == _BookingGateChoice.signIn) {
    await Navigator.of(context).pushNamed(AppRoutes.login);
  } else {
    await Navigator.of(context).pushNamed(
      '${AppRoutes.register}?role=${UserRole.customer.apiValue}',
      arguments: UserRole.customer,
    );
  }
}

/// Shows a friendly Sign In / Create Account prompt when AI Diagnosis requires login
/// or when the user's session token has expired.
Future<void> showDiagnosisAuthPrompt(
  BuildContext context, {
  bool isSessionExpired = false,
}) async {
  AuthProvider? auth;
  try {
    auth = context.read<AuthProvider>();
  } on ProviderNotFoundException {
    auth = null;
  }

  final isUrdu = context.readIsUrdu;
  final choice = await showAppBottomSheet<_BookingGateChoice>(
    context,
    title: isSessionExpired
        ? (isUrdu
            ? 'آپ کا سیشن ختم ہو گیا ہے۔ دوبارہ سائن ان کریں۔'
            : 'Session expired. Please sign in again.')
        : (isUrdu
            ? 'AI تشخیص کے لیے سائن ان کریں۔'
            : 'Sign in to use AI Diagnosis.'),
    subtitle: isUrdu
        ? 'تصویر یا مسئلے کی تشخیص کے لیے اپنے کسٹمر اکاؤنٹ سے سائن ان کریں۔'
        : 'Sign in or create a customer account to analyze photos and get AI troubleshooting.',
    child: _BookingAuthPromptBody(
      worker: null,
      isUrdu: isUrdu,
      signInKey: const ValueKey('diagnosis_gate_sign_in_btn'),
      registerKey: const ValueKey('diagnosis_gate_register_btn'),
      cancelKey: const ValueKey('diagnosis_gate_cancel_btn'),
    ),
  );

  if (choice == null || !context.mounted) return;

  auth?.clearPendingBooking();

  if (choice == _BookingGateChoice.signIn) {
    await Navigator.of(context).pushNamed(AppRoutes.login);
  } else {
    await Navigator.of(context).pushNamed(
      '${AppRoutes.register}?role=${UserRole.customer.apiValue}',
      arguments: UserRole.customer,
    );
  }
}

class _BookingAuthPromptBody extends StatelessWidget {
  const _BookingAuthPromptBody({
    required this.worker,
    required this.isUrdu,
    this.signInKey = const ValueKey('booking_gate_sign_in_btn'),
    this.registerKey = const ValueKey('booking_gate_register_btn'),
    this.cancelKey = const ValueKey('booking_gate_cancel_btn'),
  });

  final PublicWorkerModel? worker;
  final bool isUrdu;
  final Key signInKey;
  final Key registerKey;
  final Key cancelKey;

  static final _rateFormat = NumberFormat('#,##0', 'en_US');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (worker != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: semantic.tealSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: colors.primary.withValues(alpha: 0.14),
                  child: Text(
                    worker!.name.isNotEmpty
                        ? worker!.name[0].toUpperCase()
                        : 'K',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker!.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${worker!.category.localizedLabel(isUrdu)} · ${worker!.area} · PKR ${_rateFormat.format(worker!.rate)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: semantic.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (worker!.isVerified)
                  Icon(
                    Icons.verified_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppButton(
          key: signInKey,
          label: isUrdu ? 'سائن ان کریں' : 'Sign In',
          icon: Icons.login_rounded,
          onPressed: () =>
              Navigator.of(context).pop(_BookingGateChoice.signIn),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          key: registerKey,
          label: isUrdu ? 'اکاؤنٹ بنائیں' : 'Create Account',
          icon: Icons.person_add_outlined,
          variant: AppButtonVariant.outline,
          onPressed: () =>
              Navigator.of(context).pop(_BookingGateChoice.register),
        ),
        const SizedBox(height: AppSpacing.xs),
        TextButton(
          key: cancelKey,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            isUrdu ? 'ابھی نہیں' : 'Not now',
            style: theme.textTheme.labelLarge?.copyWith(
              color: semantic.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
