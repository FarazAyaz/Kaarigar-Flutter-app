import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../../services/id_scanner_service.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../models/verification_model.dart';
import '../providers/worker_provider.dart';
import '../widgets/unverified_notice_banner.dart';

class VerificationFormScreen extends StatefulWidget {
  const VerificationFormScreen({super.key});

  @override
  State<VerificationFormScreen> createState() => _VerificationFormScreenState();
}

class _VerificationFormScreenState extends State<VerificationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _cnicController = TextEditingController();
  final _skillDetailsController = TextEditingController();
  final _imagePicker = ImagePicker();

  Uint8List? _pickedImageBytes;
  String? _pickedFileName;
  String? _pickedFilePath;
  IdScanResult? _scanResult;
  bool _isScanning = false;
  bool _showRawOcr = false;

  @override
  void initState() {
    super.initState();
    final latest = context.read<WorkerProvider>().verification.latestRequest;
    if (latest != null) {
      final parsed = CnicTextParser.parseIdentityDetailsString(
        latest.identityDetails,
      );
      if (parsed.cnic != null) {
        _cnicController.text = parsed.cnic!;
      } else {
        _cnicController.text = latest.identityDetails;
      }
      if (parsed.name != null) {
        _nameController.text = parsed.name!;
      }
      _skillDetailsController.text = latest.skillDetails;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cnicController.dispose();
    _skillDetailsController.dispose();
    super.dispose();
  }

  Future<void> _pickAndOptionallyScan(
    ImageSource source, {
    required bool autoScan,
  }) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 88,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          message: 'Image exceeds 5 MB limit. Please select a smaller photo.',
          type: AppSnackBarType.warning,
        );
        return;
      }

      setState(() {
        _pickedImageBytes = bytes;
        _pickedFileName = picked.name;
        _pickedFilePath = kIsWeb ? null : picked.path;
        _scanResult = null;
      });

      if (autoScan && mounted) {
        await _runOcrOnCurrentImage();
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: 'Unable to access image right now. You can still enter CNIC details manually.',
        type: AppSnackBarType.warning,
      );
    }
  }

  Future<void> _openScanCnicPicker() async {
    final scanner = context.read<IdScannerService>();
    if (!scanner.isAvailable) {
      showAppSnackBar(
        context,
        message: scanner.statusHint,
        type: AppSnackBarType.info,
      );
      return;
    }

    final source = await showAppBottomSheet<ImageSource>(
      context,
      title: 'Scan CNIC',
      subtitle:
          'Capture or choose a clear photo of the front of your CNIC. Text is recognized on-device.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!kIsWeb) ...[
            AppButton(
              label: 'Capture with Camera',
              icon: Icons.camera_alt_rounded,
              onPressed: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: 'Choose from Gallery',
            icon: Icons.photo_library_outlined,
            variant: kIsWeb
                ? AppButtonVariant.primary
                : AppButtonVariant.outline,
            onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
        ],
      ),
    );

    if (source == null || !mounted) return;
    await _pickAndOptionallyScan(source, autoScan: true);
  }

  Future<void> _runOcrOnCurrentImage() async {
    final scanner = context.read<IdScannerService>();
    if (!scanner.isAvailable) {
      showAppSnackBar(
        context,
        message: scanner.statusHint,
        type: AppSnackBarType.info,
      );
      return;
    }

    if (_pickedImageBytes == null) {
      await _openScanCnicPicker();
      return;
    }

    setState(() => _isScanning = true);
    try {
      final result = await scanner.scanIdDocument(
        _pickedImageBytes!,
        fileName: _pickedFileName,
        imagePath: _pickedFilePath,
      );
      if (!mounted) return;

      if (result == null) {
        showAppSnackBar(
          context,
          message: 'Could not scan this photo. Please enter your CNIC details manually.',
          type: AppSnackBarType.warning,
        );
        return;
      }

      setState(() {
        _scanResult = result;
        if (result.hasCnic) {
          _cnicController.text = result.cnicNumber!;
        }
        if (result.hasName) {
          _nameController.text = result.fullName!;
        }
      });

      if (result.hasCnic && result.hasName) {
        showAppSnackBar(
          context,
          message: 'CNIC & name auto-filled! Review and edit if needed.',
          type: AppSnackBarType.success,
        );
      } else if (result.hasIdentityDetails) {
        showAppSnackBar(
          context,
          message:
              'Partially extracted from CNIC. Please verify and complete any missing field.',
          type: AppSnackBarType.info,
        );
      } else {
        showAppSnackBar(
          context,
          message:
              'Low confidence scan — could not match 5-7-1 CNIC pattern. Please enter details below.',
          type: AppSnackBarType.warning,
        );
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: 'OCR failed on this photo. You can still type your CNIC details below.',
        type: AppSnackBarType.warning,
      );
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  String _composeIdentityDetails() {
    final cnic = _cnicController.text.trim();
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      return 'CNIC: $cnic';
    }
    return 'CNIC: $cnic | Name: $name';
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final workerProvider = context.read<WorkerProvider>();
    final ok = await workerProvider.submitVerification(
      identityDetails: _composeIdentityDetails(),
      extractedText: _scanResult?.rawText,
      skillDetails: _skillDetailsController.text,
      documentBytes: _pickedImageBytes,
      documentFileName: _pickedFileName,
    );

    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        message: 'Verification request submitted for admin review!',
        type: AppSnackBarType.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final workerProvider = context.watch<WorkerProvider>();
    final scanner = context.read<IdScannerService>();

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(title: const Text('Apply for Verification')),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.sm,
              AppSpacing.screenPadding,
              AppSpacing.xl,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  UnverifiedNoticeBanner(
                    hasProfile: workerProvider.hasProfile,
                    status: workerProvider.verification.status ==
                            VerificationStatusType.rejected
                        ? VerificationStatusType.rejected
                        : VerificationStatusType.notSubmitted,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  InlineErrorBanner(
                    message: workerProvider.actionError,
                    onDismiss: workerProvider.clearActionError,
                  ),
                  // CNIC Photo + On-Device ML Kit Scan Card
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: semantic.tealSurface,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  Icons.document_scanner_outlined,
                                  size: 22,
                                  color: colors.primary,
                                ),
                              ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CNIC / ID Document & OCR Scan',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    'Scan your CNIC to auto-fill Name & 5-7-1 number (JPG/PNG, max 5 MB)',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        // Prominent "Scan CNIC" CTA
                        AppButton(
                          label: _isScanning
                              ? 'Recognizing CNIC text...'
                              : 'Scan CNIC',
                          icon: Icons.qr_code_scanner_rounded,
                          variant: AppButtonVariant.secondary,
                          size: AppButtonSize.medium,
                          isLoading: _isScanning,
                          onPressed: (workerProvider.isSubmittingVerification ||
                                  _isScanning)
                              ? null
                              : _openScanCnicPicker,
                        ),
                        if (!scanner.isAvailable) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            scanner.statusHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: semantic.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        if (_pickedImageBytes != null) ...[
                          ClipRRect(
                            borderRadius: AppSpacing.borderRadiusMd,
                            child: Image.memory(
                              _pickedImageBytes!,
                              height: 170,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_pickedFileName ?? 'cnic_photo.jpg'} · ${(_pickedImageBytes!.lengthInBytes / 1024).round()} KB',
                                  style: theme.textTheme.bodySmall,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (scanner.isAvailable)
                                TextButton.icon(
                                  onPressed: _isScanning
                                      ? null
                                      : _runOcrOnCurrentImage,
                                  icon: const Icon(
                                    Icons.refresh_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Re-scan'),
                                ),
                              TextButton.icon(
                                onPressed:
                                    workerProvider.isSubmittingVerification
                                        ? null
                                        : () => setState(() {
                                              _pickedImageBytes = null;
                                              _pickedFileName = null;
                                              _pickedFilePath = null;
                                              _scanResult = null;
                                            }),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                label: const Text('Remove'),
                              ),
                            ],
                          ),
                        ] else ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.md,
                            ),
                            decoration: BoxDecoration(
                              color: semantic.tealSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: colors.primary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_outlined,
                                  size: 30,
                                  color: semantic.textSecondary,
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Or attach a CNIC photo manually',
                                  style: theme.textTheme.labelMedium,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    AppButton(
                                      label: 'Gallery',
                                      icon: Icons.photo_library_outlined,
                                      variant: AppButtonVariant.outline,
                                      size: AppButtonSize.medium,
                                      fullWidth: false,
                                      onPressed: workerProvider
                                              .isSubmittingVerification
                                          ? null
                                          : () => _pickAndOptionallyScan(
                                                ImageSource.gallery,
                                                autoScan: scanner.isAvailable,
                                              ),
                                    ),
                                    if (!kIsWeb)
                                      AppButton(
                                        label: 'Camera',
                                        icon: Icons.camera_alt_outlined,
                                        variant: AppButtonVariant.outline,
                                        size: AppButtonSize.medium,
                                        fullWidth: false,
                                        onPressed: workerProvider
                                                .isSubmittingVerification
                                            ? null
                                            : () => _pickAndOptionallyScan(
                                                  ImageSource.camera,
                                                  autoScan: scanner.isAvailable,
                                                ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_scanResult != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          _buildOcrConfidenceCard(context, _scanResult!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Editable Extracted Identity & Skills Card
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Identity & Skills',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Values scanned from your CNIC can be edited freely below.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: semantic.textMuted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Full Name (as on CNIC)',
                          hint: 'e.g. Imran Ali Khan',
                          controller: _nameController,
                          prefixIcon: Icons.person_outline_rounded,
                          textInputAction: TextInputAction.next,
                          enabled: !workerProvider.isSubmittingVerification,
                          validator: (v) {
                            if (v == null || v.trim().length < 3) {
                              return 'Enter your full name as printed on your CNIC';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'CNIC Number (5-7-1 format)',
                          hint: 'e.g. 61101-1234567-1',
                          controller: _cnicController,
                          prefixIcon: Icons.badge_outlined,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          enabled: !workerProvider.isSubmittingVerification,
                          validator: (v) {
                            final value = v?.trim() ?? '';
                            if (value.isEmpty) {
                              return 'Enter your 13-digit CNIC number (XXXXX-XXXXXXX-X)';
                            }
                            if (!CnicTextParser.strictCnicRegex
                                .hasMatch(value)) {
                              return 'Use standard 5-7-1 CNIC format (e.g. 61101-1234567-1)';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          label: 'Skills, Experience & Certifications',
                          hint:
                              'Describe your trade experience, workshop/area, or certificates (e.g. NAVTTC)',
                          controller: _skillDetailsController,
                          maxLines: 4,
                          enabled: !workerProvider.isSubmittingVerification,
                          validator: (v) {
                            if (v == null || v.trim().length < 10) {
                              return 'Please provide at least 10 characters about your skills & experience';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Submit Verification Request',
                    icon: Icons.verified_user_rounded,
                    isLoading: workerProvider.isSubmittingVerification,
                    onPressed: workerProvider.isSubmittingVerification
                        ? null
                        : _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOcrConfidenceCard(BuildContext context, IdScanResult result) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final level = result.confidenceLevel;

    final Color accent = switch (level) {
      ScanConfidenceLevel.high => semantic.success,
      ScanConfidenceLevel.medium => semantic.warning,
      ScanConfidenceLevel.low => semantic.error,
    };
    final Color surface = switch (level) {
      ScanConfidenceLevel.high => semantic.successSurface,
      ScanConfidenceLevel.medium => semantic.warningSurface,
      ScanConfidenceLevel.low => semantic.errorSurface,
    };
    final IconData icon = switch (level) {
      ScanConfidenceLevel.high => Icons.check_circle_outline_rounded,
      ScanConfidenceLevel.medium => Icons.info_outline_rounded,
      ScanConfidenceLevel.low => Icons.warning_amber_rounded,
    };
    final percent = ((result.confidence ?? 0) * 100).round();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: AppSpacing.borderRadiusMd,
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  '${level.label} ($percent%)',
                  style: theme.textTheme.labelLarge?.copyWith(color: accent),
                ),
              ),
              if (result.hasRawText)
                TextButton(
                  onPressed: () => setState(() => _showRawOcr = !_showRawOcr),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(_showRawOcr ? 'Hide OCR' : 'Raw OCR'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            result.displayHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: 6,
            children: [
              _OcrFieldChip(
                label: result.hasCnic
                    ? 'CNIC: ${result.cnicNumber}'
                    : 'CNIC not matched',
                detected: result.hasCnic,
              ),
              _OcrFieldChip(
                label: result.hasName
                    ? 'Name: ${result.fullName}'
                    : 'Name not matched',
                detected: result.hasName,
              ),
            ],
          ),
          if (_showRawOcr && result.hasRawText) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.xs + 2),
              decoration: BoxDecoration(
                color: semantic.surfaceElevated,
                borderRadius: AppSpacing.borderRadiusSm,
                border: Border.all(color: semantic.border),
              ),
              child: SelectableText(
                result.rawText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OcrFieldChip extends StatelessWidget {
  const _OcrFieldChip({
    required this.label,
    required this.detected,
  });

  final String label;
  final bool detected;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: semantic.surfaceElevated,
        borderRadius: AppSpacing.borderRadiusPill,
        border: Border.all(
          color: detected ? semantic.success.withValues(alpha: 0.45) : semantic.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            detected ? Icons.check_rounded : Icons.edit_outlined,
            size: 13,
            color: detected ? semantic.success : semantic.textMuted,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ),
    );
  }
}
