import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_spacing.dart';
import '../widgets/widgets.dart';
import 'feedback_helpers.dart';

/// Friendly runtime permission helper with clear Urdu/English explanation sheets
/// before requesting Microphone, Camera, or Photos access.
class PermissionHelper {
  PermissionHelper._();

  static Future<bool> ensurePermission(
    BuildContext context, {
    required Permission permission,
    required String title,
    required String explanation,
    bool isUrdu = false,
  }) async {
    if (kIsWeb) return true;
    final current = await permission.status;
    if (current.isGranted || current.isLimited) return true;

    if (!context.mounted) return false;
    final proceed = await showAppBottomSheet<bool>(
      context,
      title: title,
      subtitle: explanation,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            label: current.isPermanentlyDenied
                ? (isUrdu ? 'سیٹنگز کھولیں' : 'Open App Settings')
                : (isUrdu ? 'اجازت دیں' : 'Allow Access'),
            icon: current.isPermanentlyDenied
                ? Icons.settings_outlined
                : Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppButton(
            label: isUrdu ? 'ابھی نہیں' : 'Not now',
            variant: AppButtonVariant.outline,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );

    if (proceed != true) return false;
    if (current.isPermanentlyDenied) {
      await openAppSettings();
      return false;
    }

    final result = await permission.request();
    return result.isGranted || result.isLimited;
  }
}
