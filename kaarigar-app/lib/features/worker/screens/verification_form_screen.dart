import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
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
  const VerificationFormScreen({
    super.key,
    this.initialFrontImage,
    this.initialBackImage,
  });

  /// Optional pre-attached images (used by widget tests; null in normal flow).
  final ({Uint8List bytes, String fileName})? initialFrontImage;
  final ({Uint8List bytes, String fileName})? initialBackImage;

  @override
  State<VerificationFormScreen> createState() => _VerificationFormScreenState();
}

class _VerificationFormScreenState extends State<VerificationFormScreen> {
  static const int _maxImageBytes = 5 * 1024 * 1024;
  static const Set<String> _allowedExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _fatherNameController = TextEditingController();
  final _cnicController = TextEditingController();
  final _dobController = TextEditingController();
  final _issueDateController = TextEditingController();
  final _expiryDateController = TextEditingController();
  final _addressController = TextEditingController();
  final _skillDetailsController = TextEditingController();
  final _imagePicker = ImagePicker();
  final Set<String> _manuallyEditedFields = {};
  String? _detectedGender;

  Uint8List? _frontBytes;
  String? _frontFileName;
  String? _frontFilePath;

  Uint8List? _backBytes;
  String? _backFileName;

  IdScanResult? _scanResult;
  bool _isScanning = false;
  bool _showRawOcr = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialFrontImage != null) {
      _frontBytes = widget.initialFrontImage!.bytes;
      _frontFileName = widget.initialFrontImage!.fileName;
    }
    if (widget.initialBackImage != null) {
      _backBytes = widget.initialBackImage!.bytes;
      _backFileName = widget.initialBackImage!.fileName;
    }

    final latest = context.read<WorkerProvider>().verification.latestRequest;
    if (latest != null) {
      final fields = latest.extractedFields;
      if (fields != null && fields.hasAnyField) {
        if (fields.fullName != null) _nameController.text = fields.fullName!;
        if (fields.fatherOrHusbandName != null) {
          _fatherNameController.text = fields.fatherOrHusbandName!;
        }
        if (fields.cnicNumber != null) {
          _cnicController.text = fields.cnicNumber!;
        }
        if (fields.dateOfBirth != null) {
          _dobController.text = fields.dateOfBirth!;
        }
        if (fields.issueDate != null) {
          _issueDateController.text = fields.issueDate!;
        }
        if (fields.expiryDate != null) {
          _expiryDateController.text = fields.expiryDate!;
        }
        if (fields.address != null) {
          _addressController.text = fields.address!;
        }
        _detectedGender = fields.gender;
      } else {
        final parsed = CnicTextParser.parseIdentityDetailsString(
          latest.identityDetails,
        );
        _cnicController.text = parsed.cnic ?? latest.identityDetails;
        if (parsed.name != null) _nameController.text = parsed.name!;
      }
      _skillDetailsController.text = latest.skillDetails;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _fatherNameController.dispose();
    _cnicController.dispose();
    _dobController.dispose();
    _issueDateController.dispose();
    _expiryDateController.dispose();
    _addressController.dispose();
    _skillDetailsController.dispose();
    super.dispose();
  }

  bool _hasValidImageExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return true;
    final ext = fileName.substring(dot + 1).toLowerCase();
    return _allowedExtensions.contains(ext);
  }

  Future<void> _pickCnicImage({
    required bool isFront,
    required ImageSource source,
    bool autoScanAfterPick = false,
  }) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1800,
        imageQuality: 88,
      );
      if (picked == null) return;

      if (!_hasValidImageExtension(picked.name)) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          message: 'Unsupported file type. Please choose a JPG, PNG, or WebP image.',
          type: AppSnackBarType.warning,
        );
        return;
      }

      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > _maxImageBytes) {
        if (!mounted) return;
        showAppSnackBar(
          context,
          message: 'Image exceeds the 5 MB limit. Please capture or pick a smaller photo.',
          type: AppSnackBarType.warning,
        );
        return;
      }

      setState(() {
        if (isFront) {
          _frontBytes = bytes;
          _frontFileName = picked.name;
          _frontFilePath = kIsWeb ? null : picked.path;
          _manuallyEditedFields.clear();
        } else {
          _backBytes = bytes;
          _backFileName = picked.name;
        }
      });

      if (autoScanAfterPick && mounted && _frontBytes != null) {
        await _runCnicOcr();
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: 'Could not access camera or gallery. You can still enter CNIC details manually.',
        type: AppSnackBarType.warning,
      );
    }
  }

  Future<void> _openCapturePicker({required bool isFront}) async {
    final sideLabel = isFront ? 'CNIC Front Side' : 'CNIC Back Side';
    final source = await showAppBottomSheet<ImageSource>(
      context,
      title: sideLabel,
      subtitle:
          'Place your Pakistani CNIC flat in bright light with all text clearly visible.',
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
            variant:
                kIsWeb ? AppButtonVariant.primary : AppButtonVariant.outline,
            onPressed: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
        ],
      ),
    );

    if (source == null || !mounted) return;
    await _pickCnicImage(
      isFront: isFront,
      source: source,
      autoScanAfterPick: false,
    );
  }

  void _applyOcrResult(IdScanResult result) {
    void setIfNotManuallyEdited(
      String key,
      TextEditingController ctrl,
      String? extracted,
    ) {
      if (extracted == null || extracted.trim().isEmpty) return;
      if (_manuallyEditedFields.contains(key) && ctrl.text.trim().isNotEmpty) {
        return;
      }
      ctrl.text = extracted.trim();
    }

    setState(() {
      _scanResult = result;
      if (result.hasName) {
        setIfNotManuallyEdited('fullName', _nameController, result.fullName);
      }
      if (result.hasFatherOrHusbandName) {
        setIfNotManuallyEdited(
          'fatherOrHusbandName',
          _fatherNameController,
          result.fatherOrHusbandName,
        );
      }
      if (result.hasCnic) {
        setIfNotManuallyEdited('cnicNumber', _cnicController, result.cnicNumber);
      }
      if (result.hasDateOfBirth) {
        setIfNotManuallyEdited('dateOfBirth', _dobController, result.dateOfBirth);
      }
      if (result.hasIssueDate) {
        setIfNotManuallyEdited('issueDate', _issueDateController, result.issueDate);
      }
      if (result.hasExpiryDate) {
        setIfNotManuallyEdited(
          'expiryDate',
          _expiryDateController,
          result.expiryDate,
        );
      }
      if (result.hasAddress) {
        setIfNotManuallyEdited('address', _addressController, result.address);
      }
      if (result.hasGender) {
        _detectedGender = result.gender;
      }
    });
  }

  Future<void> _runCnicOcr() async {
    if (_frontBytes == null) {
      showAppSnackBar(
        context,
        message: 'Please capture or select the CNIC front-side photo first.',
        type: AppSnackBarType.warning,
      );
      return;
    }

    setState(() => _isScanning = true);
    final workerProvider = context.read<WorkerProvider>();
    final onDeviceScanner = context.read<IdScannerService>();

    try {
      // 1. Primary path: Node.js Tesseract.js backend OCR (works on Android, Web, Desktop without API keys)
      IdScanResult? result = await workerProvider.scanCnicDocuments(
        frontBytes: _frontBytes!,
        frontFileName: _frontFileName ?? 'cnic_front.jpg',
        backBytes: _backBytes,
        backFileName: _backFileName,
      );

      // 2. Fallback to on-device ML Kit if backend OCR was unreachable and device OCR is available
      if (result == null && onDeviceScanner.isAvailable) {
        result = await onDeviceScanner.scanIdDocument(
          _frontBytes!,
          fileName: _frontFileName,
          imagePath: _frontFilePath,
        );
      }

      if (!mounted) return;

      if (result == null) {
        showAppSnackBar(
          context,
          message: workerProvider.actionError ??
              'Could not extract CNIC text. Please retake a clearer photo or enter details manually.',
          type: AppSnackBarType.warning,
        );
        return;
      }

      _applyOcrResult(result);

      if (result.hasCnic && result.hasName) {
        showAppSnackBar(
          context,
          message:
              'CNIC details extracted! Please review and edit any missing or misread fields below.',
          type: AppSnackBarType.success,
        );
      } else if (result.hasIdentityDetails || result.hasFatherOrHusbandName) {
        showAppSnackBar(
          context,
          message:
              'Partially extracted from CNIC. Please review and fill in any missing fields.',
          type: AppSnackBarType.info,
        );
      } else {
        showAppSnackBar(
          context,
          message:
              'Could not read CNIC clearly. Retake in bright light or type your details below.',
          type: AppSnackBarType.warning,
        );
      }
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        message: 'OCR failed on this image. You can still type your CNIC details below.',
        type: AppSnackBarType.warning,
      );
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  String _composeIdentityDetails() {
    final cnic = _cnicController.text.trim();
    final name = _nameController.text.trim();
    if (name.isEmpty) return 'CNIC: $cnic';
    return 'CNIC: $cnic | Name: $name';
  }

  CnicExtractedFields _buildReviewedFields() {
    return CnicExtractedFields(
      fullName: _nameController.text.trim(),
      fatherOrHusbandName: _fatherNameController.text.trim(),
      gender: _detectedGender,
      cnicNumber: _cnicController.text.trim(),
      dateOfBirth: _dobController.text.trim(),
      issueDate: _issueDateController.text.trim(),
      expiryDate: _expiryDateController.text.trim(),
      address: _addressController.text.trim(),
      ocrEngine: _scanResult?.ocrEngine ?? 'manual',
      confidence: _scanResult?.confidence,
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final workerProvider = context.read<WorkerProvider>();
    final ok = await workerProvider.submitVerification(
      identityDetails: _composeIdentityDetails(),
      extractedText: _scanResult?.rawText,
      extractedFields: _buildReviewedFields(),
      skillDetails: _skillDetailsController.text,
      documentBytes: _frontBytes,
      documentFileName: _frontFileName,
      backDocumentBytes: _backBytes,
      backDocumentFileName: _backFileName,
    );

    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        context,
        message: 'Verification request submitted for manual admin review!',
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
    final isUrdu = context.isUrduLocale;
    final workerProvider = context.watch<WorkerProvider>();
    final busy = workerProvider.isSubmittingVerification ||
        workerProvider.isScanningCnic ||
        _isScanning;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        appBar: AppBar(
          leading: const AppBackButton(),
          title: Text(isUrdu ? 'تصدیق کے لیے درخواست دیں' : 'Apply for Verification'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.sm,
              AppSpacing.screenPadding,
              96,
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

                  // 1. CNIC Front & Back Document Capture + OCR Scan Card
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
                                    isUrdu
                                        ? 'پاکستانی شناختی کارڈ اسکین'
                                        : 'Pakistani CNIC Document Scan',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    isUrdu
                                        ? 'فرنٹ اور بیک تصاویر لیں یا گیلری سے منتخب کریں (زیادہ سے زیادہ 5 MB)'
                                        : 'Capture or pick Front & Back photos (JPG/PNG/WebP, max 5 MB)',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Front Side Capture / Preview
                        _CnicSideBox(
                          key: const ValueKey('cnic_front_card'),
                          title: isUrdu ? 'شناختی کارڈ فرنٹ سائیڈ' : 'CNIC Front Side',
                          subtitle: isUrdu
                              ? 'تصویر، نام، والد/شوہر کا نام، شناختی کارڈ نمبر اور تاریخیں'
                              : 'Shows photo, Name, Father/Husband Name, CNIC # & Dates',
                          bytes: _frontBytes,
                          fileName: _frontFileName,
                          busy: busy,
                          onCamera: () => _pickCnicImage(
                            isFront: true,
                            source: ImageSource.camera,
                          ),
                          onGallery: () => _pickCnicImage(
                            isFront: true,
                            source: ImageSource.gallery,
                          ),
                          onReplace: () => _openCapturePicker(isFront: true),
                          onRemove: () => setState(() {
                            _frontBytes = null;
                            _frontFileName = null;
                            _frontFilePath = null;
                            _scanResult = null;
                          }),
                        ),
                        const SizedBox(height: AppSpacing.sm + 4),

                        // Back Side Capture / Preview
                        _CnicSideBox(
                          key: const ValueKey('cnic_back_card'),
                          title: isUrdu
                              ? 'شناختی کارڈ بیک سائیڈ (تجویز کردہ)'
                              : 'CNIC Back Side (Recommended)',
                          subtitle: isUrdu
                              ? 'ایڈمن کی تصدیق کے لیے پتہ اور QR کوڈ دکھاتی ہے'
                              : 'Shows address & QR code for admin verification',
                          bytes: _backBytes,
                          fileName: _backFileName,
                          busy: busy,
                          onCamera: () => _pickCnicImage(
                            isFront: false,
                            source: ImageSource.camera,
                          ),
                          onGallery: () => _pickCnicImage(
                            isFront: false,
                            source: ImageSource.gallery,
                          ),
                          onReplace: () => _openCapturePicker(isFront: false),
                          onRemove: () => setState(() {
                            _backBytes = null;
                            _backFileName = null;
                          }),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Scan CNIC with OCR button
                        AppButton(
                          key: const ValueKey('cnic_scan_btn'),
                          label: _isScanning
                              ? (isUrdu ? 'شناختی کارڈ اسکین ہو رہا ہے...' : 'Scanning CNIC text...')
                              : (isUrdu ? 'شناختی کارڈ اسکین کریں' : 'Scan CNIC'),
                          icon: Icons.qr_code_scanner_rounded,
                          variant: AppButtonVariant.secondary,
                          size: AppButtonSize.medium,
                          isLoading: _isScanning,
                          onPressed: busy
                              ? null
                              : (_frontBytes != null
                                  ? _runCnicOcr
                                  : () => _openCapturePicker(isFront: true)),
                        ),
                        const SizedBox(height: AppSpacing.xs + 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: semantic.textMuted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                isUrdu
                                    ? 'صرف ایڈمن کے جائزے کے لیے نجی طور پر محفوظ کی جاتی ہے (عوامی پروفائل میں ظاہر نہیں ہوتی)۔ OCR صرف چھپا ہوا متن پڑھتا ہے، نادرا تصدیق نہیں کرتا۔'
                                    : 'Stored privately for admin review only (never shown publicly). OCR reads printed text only and does not perform NADRA verification.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: semantic.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),

                        if (_scanResult != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          _buildOcrConfidenceCard(context, _scanResult!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // 2. Review & Edit All Extracted CNIC Fields + Trade Skills
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isUrdu
                              ? 'شناختی کارڈ کی معلومات دیکھیں اور درست کریں'
                              : 'Review & Edit CNIC Information',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isUrdu
                              ? 'جمع کرانے سے پہلے OCR سے نکالی گئی ہر تفصیل چیک کریں اور درست کریں۔'
                              : 'Verify every field extracted by OCR and correct any errors before submitting.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: semantic.textMuted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          key: const ValueKey('cnic_field_name'),
                          label: isUrdu
                              ? 'پورا نام (شناختی کارڈ کے مطابق)'
                              : 'Full Name (as on CNIC)',
                          hint: 'e.g. Imran Ali Khan',
                          controller: _nameController,
                          prefixIcon: Icons.person_outline_rounded,
                          textInputAction: TextInputAction.next,
                          enabled: !workerProvider.isSubmittingVerification,
                          onChanged: (_) => _manuallyEditedFields.add('fullName'),
                          validator: (v) {
                            if (v == null || v.trim().length < 3) {
                              return context.trRead(
                                'Enter your full name as printed on your CNIC',
                                'شناختی کارڈ پر درج اپنا پورا نام لکھیں',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm + 4),
                        AppTextField(
                          key: const ValueKey('cnic_field_father'),
                          label: isUrdu ? 'والد / شوہر کا نام' : 'Father / Husband Name',
                          hint: 'e.g. Muhammad Tariq',
                          controller: _fatherNameController,
                          prefixIcon: Icons.family_restroom_outlined,
                          textInputAction: TextInputAction.next,
                          enabled: !workerProvider.isSubmittingVerification,
                          onChanged: (_) => _manuallyEditedFields.add('fatherOrHusbandName'),
                        ),
                        const SizedBox(height: AppSpacing.sm + 4),
                        AppTextField(
                          key: const ValueKey('cnic_field_number'),
                          label: isUrdu
                              ? 'شناختی کارڈ نمبر (5-7-1 فارمیٹ)'
                              : 'CNIC Number (5-7-1 format)',
                          hint: 'e.g. 61101-1234567-1',
                          controller: _cnicController,
                          prefixIcon: Icons.badge_outlined,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          enabled: !workerProvider.isSubmittingVerification,
                          onChanged: (_) => _manuallyEditedFields.add('cnicNumber'),
                          validator: (v) {
                            final value = v?.trim() ?? '';
                            if (value.isEmpty) {
                              return context.trRead(
                                'Enter your 13-digit CNIC number (XXXXX-XXXXXXX-X)',
                                'اپنا 13 ہندسوں کا شناختی کارڈ نمبر درج کریں (XXXXX-XXXXXXX-X)',
                              );
                            }
                            if (!CnicTextParser.strictCnicRegex
                                .hasMatch(value)) {
                              return context.trRead(
                                'Use standard 5-7-1 CNIC format (e.g. 61101-1234567-1)',
                                'درست 5-7-1 شناختی کارڈ فارمیٹ استعمال کریں (مثلاً 61101-1234567-1)',
                              );
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm + 4),
                        AppTextField(
                          key: const ValueKey('cnic_field_dob'),
                          label: isUrdu ? 'تاریخ پیدائش' : 'Date of Birth',
                          hint: 'DD/MM/YYYY',
                          controller: _dobController,
                          prefixIcon: Icons.cake_outlined,
                          textInputAction: TextInputAction.next,
                          enabled: !workerProvider.isSubmittingVerification,
                        ),
                        const SizedBox(height: AppSpacing.sm + 4),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                key: const ValueKey('cnic_field_issue'),
                                label: isUrdu ? 'تاریخ اجراء' : 'Issue Date',
                                hint: 'DD/MM/YYYY',
                                controller: _issueDateController,
                                textInputAction: TextInputAction.next,
                                enabled:
                                    !workerProvider.isSubmittingVerification,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: AppTextField(
                                key: const ValueKey('cnic_field_expiry'),
                                label: isUrdu ? 'تاریخ تنسیخ' : 'Expiry Date',
                                hint: 'DD/MM/YYYY',
                                controller: _expiryDateController,
                                textInputAction: TextInputAction.next,
                                enabled:
                                    !workerProvider.isSubmittingVerification,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        AppTextField(
                          key: const ValueKey('cnic_field_skills'),
                          label: isUrdu
                              ? 'مہارتیں، تجربہ اور سرٹیفکیٹس'
                              : 'Skills, Experience & Certifications',
                          hint: isUrdu
                              ? 'اپنے کام کا تجربہ، علاقہ یا سرٹیفکیٹس بیان کریں'
                              : 'Describe your trade experience, workshop/area, or certificates (e.g. NAVTTC)',
                          controller: _skillDetailsController,
                          maxLines: 4,
                          enabled: !workerProvider.isSubmittingVerification,
                          validator: (v) {
                            if (v == null || v.trim().length < 10) {
                              return context.trRead(
                                'Please provide at least 10 characters about your skills & experience',
                                'اپنی مہارت اور تجربے کے بارے میں کم از کم 10 حروف لکھیں',
                              );
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    key: const ValueKey('cnic_submit_btn'),
                    label: isUrdu
                        ? 'تصدیقی درخواست جمع کروائیں'
                        : 'Submit Verification Request',
                    icon: Icons.verified_user_rounded,
                    isLoading: workerProvider.isSubmittingVerification,
                    onPressed: busy ? null : _submit,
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
      key: const ValueKey('cnic_ocr_summary_card'),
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
                  '${level.label} ($percent%)${result.ocrEngine != null ? ' · ${result.ocrEngine}' : ''}',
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
                label: result.hasName
                    ? 'Name: ${result.fullName}'
                    : 'Name not read',
                detected: result.hasName,
              ),
              _OcrFieldChip(
                label: result.hasFatherOrHusbandName
                    ? 'Father/Husband: ${result.fatherOrHusbandName}'
                    : 'Father/Husband not read',
                detected: result.hasFatherOrHusbandName,
              ),
              _OcrFieldChip(
                label: result.hasCnic
                    ? 'CNIC: ${result.cnicNumber}'
                    : 'CNIC not matched',
                detected: result.hasCnic,
              ),
              _OcrFieldChip(
                label: result.hasDateOfBirth
                    ? 'DOB: ${result.dateOfBirth}'
                    : 'DOB not read',
                detected: result.hasDateOfBirth,
              ),
              if (result.hasGender)
                _OcrFieldChip(
                  label: 'Gender: ${result.gender}',
                  detected: true,
                ),
              if (result.hasAddress)
                _OcrFieldChip(
                  label: 'Address read',
                  detected: true,
                ),
              _OcrFieldChip(
                label: result.hasIssueDate
                    ? 'Issue: ${result.issueDate}'
                    : 'Issue not read',
                detected: result.hasIssueDate,
              ),
              _OcrFieldChip(
                label: result.hasExpiryDate
                    ? 'Expiry: ${result.expiryDate}'
                    : 'Expiry not read',
                detected: result.hasExpiryDate,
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

class _CnicSideBox extends StatelessWidget {
  const _CnicSideBox({
    super.key,
    required this.title,
    required this.subtitle,
    required this.bytes,
    required this.fileName,
    required this.busy,
    required this.onCamera,
    required this.onGallery,
    required this.onReplace,
    required this.onRemove,
  });

  final String title;
  final String subtitle;
  final Uint8List? bytes;
  final String? fileName;
  final bool busy;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      decoration: BoxDecoration(
        color: semantic.tealSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (bytes != null) ...[
            ClipRRect(
              borderRadius: AppSpacing.borderRadiusMd,
              child: Image.memory(
                bytes!,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  height: 100,
                  color: semantic.surfaceElevated,
                  alignment: Alignment.center,
                  child: const Text('Image selected'),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${fileName ?? 'cnic.jpg'} · ${(bytes!.lengthInBytes / 1024).round()} KB',
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton.icon(
                  onPressed: busy ? null : onReplace,
                  icon: const Icon(Icons.replay_rounded, size: 16),
                  label: Text(isUrdu ? 'دوبارہ لیں' : 'Retake'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : onRemove,
                  icon: const Icon(Icons.delete_outline, size: 16),
                  label: Text(isUrdu ? 'ہٹائیں' : 'Remove'),
                ),
              ],
            ),
          ] else ...[
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (!kIsWeb)
                  AppButton(
                    label: isUrdu ? 'کیمرہ' : 'Camera',
                    icon: Icons.camera_alt_outlined,
                    variant: AppButtonVariant.primary,
                    size: AppButtonSize.medium,
                    fullWidth: false,
                    onPressed: busy ? null : onCamera,
                  ),
                AppButton(
                  label: isUrdu ? 'گیلری' : 'Gallery',
                  icon: Icons.photo_library_outlined,
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  fullWidth: false,
                  onPressed: busy ? null : onGallery,
                ),
              ],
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
          color: detected
              ? semantic.success.withValues(alpha: 0.45)
              : semantic.border,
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
