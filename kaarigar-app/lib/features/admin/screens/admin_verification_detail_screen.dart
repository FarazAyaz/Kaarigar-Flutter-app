import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/widgets/widgets.dart';
import '../../../services/id_scanner_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../auth/widgets/inline_error_banner.dart';
import '../../worker/models/verification_model.dart';
import '../models/admin_verification_model.dart';
import '../providers/admin_provider.dart';

class AdminVerificationDetailScreen extends StatefulWidget {
  const AdminVerificationDetailScreen({
    super.key,
    required this.verificationId,
  });

  final String verificationId;

  @override
  State<AdminVerificationDetailScreen> createState() =>
      _AdminVerificationDetailScreenState();
}

class _AdminVerificationDetailScreenState
    extends State<AdminVerificationDetailScreen> {
  AdminVerificationItem? _item;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final cached = context
        .read<AdminProvider>()
        .findVerificationById(widget.verificationId);
    if (cached != null) {
      _item = cached;
      _loading = false;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshDetail());
  }

  Future<void> _refreshDetail() async {
    final adminProvider = context.read<AdminProvider>();
    final fresh =
        await adminProvider.loadVerificationDetail(widget.verificationId);
    if (!mounted) return;
    setState(() {
      if (fresh != null) _item = fresh;
      _loading = false;
    });
  }

  Future<void> _startDecisionFlow({required bool approve}) async {
    final item = _item;
    if (item == null) return;

    final isUrdu = context.readIsUrdu;
    final remark = await showAppBottomSheet<String>(
      context,
      title: approve
          ? (isUrdu ? 'تصدیق منظور کریں' : 'Approve Verification')
          : (isUrdu ? 'تصدیق مسترد کریں' : 'Reject Verification'),
      subtitle: approve
          ? (isUrdu
              ? '${item.workerName} کے لیے اختیاری منظوری نوٹ'
              : 'Optional approval note for ${item.workerName}')
          : (isUrdu
              ? '${item.workerName} کی درخواست مسترد کرنے کی وجہ لکھیں'
              : 'Explain why ${item.workerName}\'s submission is rejected'),
      child: _RemarkSheetForm(approve: approve),
    );

    if (remark == null || !mounted) return;

    final semantic = context.semanticColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          icon: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: approve ? semantic.tealSurface : semantic.errorSurface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              approve
                  ? Icons.verified_rounded
                  : Icons.warning_amber_rounded,
              color: approve
                  ? Theme.of(context).colorScheme.primary
                  : semantic.error,
              size: 28,
            ),
          ),
          title: Text(
            approve
                ? (isUrdu ? 'منظوری کی تصدیق کریں' : 'Confirm Approval')
                : (isUrdu ? 'مسترد کرنے کی تصدیق کریں' : 'Confirm Rejection'),
          ),
          content: Text(
            approve
                ? (isUrdu
                    ? 'کیا ${item.workerName} کو منظور کیا جائے؟ ان کی پروفائل فوری طور پر تصدیق شدہ ہو جائے گی۔'
                    : 'Approve ${item.workerName}? Their worker profile will immediately be marked Verified and display the Verified badge to customers.')
                : (isUrdu
                    ? 'کیا ${item.workerName} کی تصدیقی درخواست مسترد کی جائے؟ انہیں آپ کی وجہ نظر آئے گی اور وہ دوبارہ درخواست دے سکیں گے۔'
                    : 'Reject ${item.workerName}\'s verification request? They will see your remark and can submit a corrected request.'),
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(isUrdu ? 'منسوخ' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: approve
                    ? Theme.of(context).colorScheme.primary
                    : semantic.error,
                foregroundColor: Colors.white,
              ),
              child: Text(
                approve
                    ? (isUrdu ? 'کاریگر منظور کریں' : 'Approve Worker')
                    : (isUrdu ? 'درخواست مسترد کریں' : 'Reject Request'),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final adminProvider = context.read<AdminProvider>();
    final updated = await adminProvider.reviewVerification(
      id: item.id,
      approve: approve,
      adminRemark: remark,
    );

    if (!mounted) return;
    if (updated != null) {
      setState(() => _item = updated);
      showAppSnackBar(
        context,
        message: approve
            ? (isUrdu
                ? '${updated.workerName} اب تصدیق شدہ ہیں!'
                : '${updated.workerName} is now Verified!')
            : (isUrdu
                ? 'تصدیقی درخواست رائے کے ساتھ مسترد کر دی گئی۔'
                : 'Verification request rejected with remark.'),
        type: approve ? AppSnackBarType.success : AppSnackBarType.warning,
      );
    }
  }

  Map<String, String>? _authHeaders(BuildContext context) {
    final token = context.read<AuthProvider>().token;
    if (token == null || token.isEmpty) return null;
    return {'Authorization': 'Bearer $token'};
  }

  void _openFullScreenImage(String imageUrl) {
    final headers = _authHeaders(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(AppSpacing.md),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Image.network(
                imageUrl,
                headers: headers,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Could not load ID photo'),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton.filled(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final adminProvider = context.watch<AdminProvider>();
    final item = _item;
    final rateFormat = NumberFormat('#,##0', 'en_US');

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(isUrdu ? 'تصدیق کی تفصیلات' : 'Verification Details'),
      ),
      body: _loading && item == null
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: [
                ShimmerLoader.workerCard(),
                const SizedBox(height: AppSpacing.md),
                ShimmerLoader.box(height: 180),
              ],
            )
          : item == null
              ? ErrorState(
                  title: adminProvider.isForbidden
                      ? (isUrdu ? 'ایڈمن رسائی درکار ہے' : 'Admin Access Required')
                      : (isUrdu ? 'درخواست نہیں ملی' : 'Request Not Found'),
                  message: adminProvider.actionError ??
                      (isUrdu
                          ? 'یہ تصدیقی درخواست لوڈ نہیں ہو سکی۔'
                          : 'Could not load this verification request.'),
                  onRetry: _refreshDetail,
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenPadding,
                          AppSpacing.sm,
                          AppSpacing.screenPadding,
                          AppSpacing.lg,
                        ),
                        children: [
                          InlineErrorBanner(
                            message: adminProvider.actionError,
                            onDismiss: adminProvider.clearActionError,
                          ),
                          // Worker info card
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 54,
                                      height: 54,
                                      decoration: BoxDecoration(
                                        color: semantic.tealSurface,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: colors.primary
                                              .withValues(alpha: 0.2),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        (item.workerName.isNotEmpty
                                                ? item.workerName[0]
                                                : 'W')
                                            .toUpperCase(),
                                        style: theme.textTheme.headlineSmall
                                            ?.copyWith(
                                          color: colors.primary,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm + 4),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Wrap(
                                            spacing: AppSpacing.xs,
                                            runSpacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                item.workerName,
                                                style:
                                                    theme.textTheme.titleLarge,
                                              ),
                                              if (item.isWorkerVerified)
                                                const VerifiedBadge(),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${item.category.label} · ${item.area} · PKR ${rateFormat.format(item.rate)}/visit',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: colors.primary,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Divider(color: semantic.border, height: 1),
                                const SizedBox(height: AppSpacing.sm + 2),
                                _InfoLine(
                                  icon: Icons.mail_outline_rounded,
                                  text: item.workerEmail,
                                ),
                                const SizedBox(height: 6),
                                _InfoLine(
                                  icon: Icons.phone_outlined,
                                  text: item.workerPhone,
                                ),
                                if (item.skills.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.sm + 2),
                                  Wrap(
                                    spacing: AppSpacing.xs,
                                    runSpacing: AppSpacing.xs,
                                    children: item.skills.map((skill) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: semantic.surfaceSubtle,
                                          borderRadius:
                                              AppSpacing.borderRadiusPill,
                                          border: Border.all(
                                            color: semantic.border,
                                          ),
                                        ),
                                        child: Text(
                                          skill,
                                          style: theme.textTheme.labelSmall,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                                if (item.bio.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    item.bio,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          // Submission details
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isUrdu
                                            ? 'جمع کرائی گئی اسناد'
                                            : 'Submitted Credentials',
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                    _StatusTag(status: item.status),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: semantic.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isUrdu ? 'شناختی تفصیلات' : 'Identity Details',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: semantic.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.identityDetails,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: semantic.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: AppSpacing.sm),
                                      Text(
                                        isUrdu ? 'مہارتیں اور تجربہ' : 'Skills & Experience',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: semantic.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.skillDetails,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: semantic.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  'Submitted on ${DateFormat('dd MMM yyyy, hh:mm a').format(item.createdAt.toLocal())}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: semantic.textMuted,
                                  ),
                                ),
                                if (item.adminRemark != null &&
                                    item.adminRemark!.trim().isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  Container(
                                    width: double.infinity,
                                    padding:
                                        const EdgeInsets.all(AppSpacing.sm + 2),
                                    decoration: BoxDecoration(
                                      color: item.status ==
                                              VerificationStatusType.rejected
                                          ? semantic.errorSurface
                                          : semantic.successSurface,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Admin Remark',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          item.adminRemark!,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: semantic.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          // ID Document Image + Extracted OCR Text comparison card
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isUrdu
                                            ? 'اپ لوڈ کردہ شناختی کارڈ اور OCR متن'
                                            : 'Uploaded ID Document & OCR Text',
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                    if (item.hasExtractedText)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: semantic.tealSurface,
                                          borderRadius:
                                              AppSpacing.borderRadiusPill,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.document_scanner_rounded,
                                              size: 13,
                                              color: colors.primary,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'OCR Scanned',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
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
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final sideBySide =
                                        constraints.maxWidth >= 460;
                                    final imageWidget = Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        _buildDocumentViewer(
                                          context,
                                          item.documentUrl,
                                          adminProvider,
                                          label: 'CNIC Front',
                                        ),
                                        if (item.hasBackDocument) ...[
                                          const SizedBox(height: AppSpacing.sm),
                                          _buildDocumentViewer(
                                            context,
                                            item.backDocumentUrl,
                                            adminProvider,
                                            label: 'CNIC Back',
                                          ),
                                        ],
                                      ],
                                    );
                                    final ocrWidget = _buildExtractedTextPanel(
                                      context,
                                      item,
                                    );

                                    if (sideBySide) {
                                      return Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            flex: 5,
                                            child: imageWidget,
                                          ),
                                          const SizedBox(width: AppSpacing.md),
                                          Expanded(
                                            flex: 5,
                                            child: ocrWidget,
                                          ),
                                        ],
                                      );
                                    }

                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        imageWidget,
                                        const SizedBox(height: AppSpacing.sm),
                                        ocrWidget,
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.isPending)
                      Container(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenPadding,
                          AppSpacing.sm + 2,
                          AppSpacing.screenPadding,
                          AppSpacing.md,
                        ),
                        decoration: BoxDecoration(
                          color: semantic.surfaceElevated,
                          border: Border(
                            top: BorderSide(color: semantic.border),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 12,
                              offset: const Offset(0, -3),
                            ),
                          ],
                        ),
                        child: SafeArea(
                          top: false,
                          child: Row(
                            children: [
                              Expanded(
                                child: AppButton(
                                  label: isUrdu ? 'مسترد کریں' : 'Reject',
                                  icon: Icons.close_rounded,
                                  variant: AppButtonVariant.danger,
                                  isLoading: adminProvider.isReviewing,
                                  onPressed: adminProvider.isReviewing
                                      ? null
                                      : () =>
                                          _startDecisionFlow(approve: false),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: AppButton(
                                  label: isUrdu ? 'منظور کریں' : 'Approve',
                                  icon: Icons.verified_rounded,
                                  isLoading: adminProvider.isReviewing,
                                  onPressed: adminProvider.isReviewing
                                      ? null
                                      : () => _startDecisionFlow(approve: true),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }

  Widget _buildDocumentViewer(
    BuildContext context,
    String? documentUrl,
    AdminProvider adminProvider, {
    String label = 'CNIC Document',
  }) {
    final semantic = context.semanticColors;
    final headers = _authHeaders(context);

    if (documentUrl == null || documentUrl.trim().isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: semantic.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: semantic.border),
        ),
        child: Column(
          children: [
            Icon(Icons.badge_outlined, size: 32, color: semantic.textMuted),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'No ID document photo uploaded',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    final resolved = adminProvider.resolveDocumentUrl(documentUrl);
    if (resolved.toLowerCase().endsWith('.pdf')) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: semantic.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: semantic.border),
        ),
        child: Row(
          children: [
            Icon(Icons.picture_as_pdf_outlined, color: semantic.error),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                documentUrl,
                style: Theme.of(context).textTheme.bodySmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () => _openFullScreenImage(resolved),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Image.network(
              resolved,
              headers: headers,
              height: 210,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return ShimmerLoader.box(height: 210);
              },
              errorBuilder: (_, _, _) => Container(
                height: 140,
                width: double.infinity,
                color: semantic.surfaceSubtle,
                alignment: Alignment.center,
                child: const Text('Could not preview ID image'),
              ),
            ),
            Positioned(
              left: 10,
              top: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: AppSpacing.borderRadiusPill,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.zoom_in_rounded, color: Colors.white, size: 15),
                    SizedBox(width: 4),
                    Text(
                      'Tap to zoom',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExtractedTextPanel(
    BuildContext context,
    AdminVerificationItem item,
  ) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;

    final fields = item.extractedFields;
    if (!item.hasExtractedText && (fields == null || !fields.hasAnyField)) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: semantic.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: semantic.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.text_snippet_outlined,
                  size: 16,
                  color: semantic.textMuted,
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'OCR Extracted Text',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'No OCR text was captured for this request. Verify the ID photo manually against the submitted credentials above (not NADRA verified).',
              style: theme.textTheme.bodySmall?.copyWith(
                color: semantic.textMuted,
              ),
            ),
          ],
        ),
      );
    }

    final ocrParsed = item.hasExtractedText
        ? CnicTextParser.parse(item.extractedText!)
        : IdScanResult(
            cnicNumber: fields?.cnicNumber,
            fullName: fields?.fullName,
          );
    final submitted = CnicTextParser.parseIdentityDetailsString(
      item.identityDetails,
    );
    final bool? cnicMatches = (ocrParsed.hasCnic && submitted.cnic != null)
        ? ocrParsed.cnicNumber == submitted.cnic
        : null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      decoration: BoxDecoration(
        color: semantic.surfaceSubtle,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: semantic.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.text_snippet_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'OCR Extracted Text',
                  style: theme.textTheme.labelLarge,
                ),
              ),
              if (cnicMatches != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: cnicMatches
                        ? semantic.successSurface
                        : semantic.warningSurface,
                    borderRadius: AppSpacing.borderRadiusPill,
                  ),
                  child: Text(
                    cnicMatches ? 'CNIC Match' : 'CNIC Edited',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cnicMatches ? semantic.success : semantic.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (fields != null && fields.hasAnyField) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: 4,
              children: [
                if (fields.fullName != null)
                  _StructuredFieldChip(label: 'Name: ${fields.fullName}'),
                if (fields.fatherOrHusbandName != null)
                  _StructuredFieldChip(
                    label: 'Father/Husband: ${fields.fatherOrHusbandName}',
                  ),
                if (fields.cnicNumber != null)
                  _StructuredFieldChip(label: 'CNIC: ${fields.cnicNumber}'),
                if (fields.dateOfBirth != null)
                  _StructuredFieldChip(label: 'DOB: ${fields.dateOfBirth}'),
                if (fields.issueDate != null)
                  _StructuredFieldChip(label: 'Issue: ${fields.issueDate}'),
                if (fields.expiryDate != null)
                  _StructuredFieldChip(label: 'Expiry: ${fields.expiryDate}'),
              ],
            ),
          ] else if (ocrParsed.hasCnic || ocrParsed.hasName) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: 4,
              children: [
                if (ocrParsed.hasCnic)
                  _StructuredFieldChip(label: 'CNIC: ${ocrParsed.cnicNumber}'),
                if (ocrParsed.hasName)
                  _StructuredFieldChip(label: 'Name: ${ocrParsed.fullName}'),
              ],
            ),
          ],
          const SizedBox(height: 6),
          Text(
            'Manual admin verification required — OCR does not verify with NADRA.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: semantic.textMuted,
              fontSize: 11.5,
            ),
          ),
          if (item.hasExtractedText) ...[
            const SizedBox(height: AppSpacing.xs + 4),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 160),
              padding: const EdgeInsets.all(AppSpacing.xs + 4),
              decoration: BoxDecoration(
                color: semantic.surfaceElevated,
                borderRadius: AppSpacing.borderRadiusSm,
                border: Border.all(color: semantic.border),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  item.extractedText!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: semantic.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Row(
      children: [
        Icon(icon, size: 16, color: semantic.textSecondary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: semantic.textPrimary,
                ),
          ),
        ),
      ],
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag({required this.status});

  final VerificationStatusType status;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    final Color fg = switch (status) {
      VerificationStatusType.approved => semantic.success,
      VerificationStatusType.rejected => semantic.error,
      VerificationStatusType.pending => semantic.warning,
      VerificationStatusType.notSubmitted => semantic.textSecondary,
    };
    final Color bg = switch (status) {
      VerificationStatusType.approved => semantic.successSurface,
      VerificationStatusType.rejected => semantic.errorSurface,
      VerificationStatusType.pending => semantic.warningSurface,
      VerificationStatusType.notSubmitted => semantic.surfaceSubtle,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppSpacing.borderRadiusPill,
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _RemarkSheetForm extends StatefulWidget {
  const _RemarkSheetForm({required this.approve});

  final bool approve;

  @override
  State<_RemarkSheetForm> createState() => _RemarkSheetFormState();
}

class _RemarkSheetFormState extends State<_RemarkSheetForm> {
  final _formKey = GlobalKey<FormState>();
  final _remarkController = TextEditingController();

  @override
  void dispose() {
    _remarkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final approve = widget.approve;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: approve ? 'Admin Remark (Optional)' : 'Rejection Reason',
            hint: approve
                ? 'e.g. CNIC and skill credentials verified.'
                : 'e.g. CNIC photo is unclear. Please upload a sharper photo.',
            controller: _remarkController,
            maxLines: 3,
            validator: (val) {
              if (!approve && (val == null || val.trim().length < 5)) {
                return 'Provide a clear reason (at least 5 characters)';
              }
              return null;
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: approve ? 'Continue to Approve' : 'Continue to Reject',
            icon: approve ? Icons.verified_rounded : Icons.cancel_outlined,
            variant:
                approve ? AppButtonVariant.primary : AppButtonVariant.danger,
            onPressed: () {
              if (!_formKey.currentState!.validate()) return;
              Navigator.of(context).pop(_remarkController.text.trim());
            },
          ),
        ],
      ),
    );
  }
}

class _StructuredFieldChip extends StatelessWidget {
  const _StructuredFieldChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semanticColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: semantic.surfaceElevated,
        borderRadius: AppSpacing.borderRadiusSm,
        border: Border.all(color: semantic.border),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}
