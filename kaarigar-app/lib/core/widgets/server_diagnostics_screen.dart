import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../localization/locale_provider.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_back_button.dart';
import 'app_button.dart';
import 'app_card.dart';

/// Simple Server Connection Diagnostics screen showing live backend, API,
/// PostgreSQL database status, base URL (without secrets), last successful
/// connection timestamp, and actionable troubleshooting tips.
class ServerDiagnosticsScreen extends StatefulWidget {
  const ServerDiagnosticsScreen({super.key, this.apiClient});

  final ApiClient? apiClient;

  @override
  State<ServerDiagnosticsScreen> createState() =>
      _ServerDiagnosticsScreenState();
}

class _ServerDiagnosticsScreenState extends State<ServerDiagnosticsScreen> {
  static final _timeFormat = DateFormat('dd MMM, hh:mm:ss a');

  bool _isChecking = false;
  ServerHealthResult? _result;

  ApiClient get _client => widget.apiClient ?? context.read<ApiClient>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runCheck());
  }

  Future<void> _runCheck() async {
    if (_isChecking) return;
    setState(() => _isChecking = true);
    final result = await _client.checkHealth();
    if (!mounted) return;
    setState(() {
      _result = result;
      _isChecking = false;
    });
  }

  String _helpfulHint(ServerHealthResult? res, bool isUrdu) {
    if (res == null) {
      return isUrdu
          ? 'سرور کنکشن کی جانچ جاری ہے...'
          : 'Checking server connection...';
    }
    if (res.isHealthy) {
      return isUrdu
          ? 'بیک اینڈ سرور، API اور PostgreSQL ڈیٹا بیس سب درست کام کر رہے ہیں۔'
          : 'Backend server, API, and PostgreSQL database are all connected and healthy.';
    }
    switch (res.errorKind) {
      case ApiErrorKind.serverNotRunning:
        return isUrdu
            ? 'Express سرور بند ہے یا کنکشن مسترد کر رہا ہے۔ لیپ ٹاپ پر .\\start-kaarigar.ps1 چلائیں اور یقینی بنائیں کہ فون اور لیپ ٹاپ ایک ہی Wi-Fi پر ہیں۔'
            : 'Backend server is not running or refused connection. Run ".\\start-kaarigar.ps1" on your laptop and confirm phone & laptop share the same Wi-Fi.';
      case ApiErrorKind.databaseUnavailable:
        return isUrdu
            ? 'Express سرور چل رہا ہے لیکن PostgreSQL ڈیٹا بیس بند ہے یا کنکشن ناکام ہے۔ پہلے PostgreSQL چلائیں۔'
            : 'Backend is running, but PostgreSQL is unreachable. Start PostgreSQL / "npm run db:local" and retry.';
      case ApiErrorKind.invalidBaseUrl:
        return isUrdu
            ? 'API بیس یو آر ایل غلط ہے یا لیپ ٹاپ کا IP بدل گیا ہے۔ نئے Wi-Fi IP کے ساتھ .\\start-kaarigar.ps1 -BuildApk چلائیں۔'
            : 'Invalid or unreachable API base URL (your laptop Wi-Fi IP may have changed). Rebuild with ".\\start-kaarigar.ps1 -BuildApk" on the current Wi-Fi.';
      case ApiErrorKind.timeout:
        return isUrdu
            ? 'سرور کی جانب سے جواب میں تاخیر ہوئی۔ Wi-Fi، Windows Firewall (پورٹ 5000 Private نیٹ ورک) اور سرور لاگز چیک کریں۔'
            : 'Request timed out. Check same Wi-Fi/hotspot, Windows Firewall (port 5000 on Private profile), and backend logs.';
      case ApiErrorKind.notFound:
        return isUrdu
            ? 'سرور ملا لیکن /health اینڈ پوائنٹ نہیں ملا (HTTP 404)۔ چیک کریں کہ API_BASE_URL درست Kaarigar سرور کی طرف ہے یا نہیں۔'
            : 'Server responded with HTTP 404 on /health. Verify API_BASE_URL points to the Kaarigar Express server.';
      case ApiErrorKind.networkError:
      case ApiErrorKind.unauthorized:
      case ApiErrorKind.other:
        return isUrdu
            ? 'نیٹ ورک کنکشن ناکام رہا۔ وائی فائی، USB کیبل، یا انٹرنیٹ کنکشن چیک کریں۔'
            : 'Network connection failed. Check Wi-Fi, USB cable, or network access and retry.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isUrdu = context.isUrduLocale;
    final res = _result;
    final lastOk = _client.lastSuccessfulConnectionAt;

    final statusColor = _isChecking
        ? colors.primary
        : (res?.isHealthy == true ? semantic.success : semantic.error);
    final statusBg = _isChecking
        ? semantic.tealSurface
        : (res?.isHealthy == true
            ? semantic.successSurface
            : semantic.errorSurface);

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(
          isUrdu ? 'سرور کنکشن کی تشخیص' : 'Server Connection Diagnostics',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screenPadding),
          children: [
            AppCard(
              borderRadius: 20,
              backgroundColor: statusBg,
              borderColor: statusColor.withValues(alpha: 0.3),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: _isChecking
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: statusColor,
                            ),
                          )
                        : Icon(
                            res?.isHealthy == true
                                ? Icons.cloud_done_rounded
                                : Icons.cloud_off_rounded,
                            color: statusColor,
                            size: 26,
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isChecking
                              ? (isUrdu
                                  ? 'کنکشن چیک کیا جا رہا ہے...'
                                  : 'Checking Connection...')
                              : (res?.isHealthy == true
                                  ? (isUrdu
                                      ? 'سب سروسز متصل ہیں'
                                      : 'Connected & Healthy')
                                  : (isUrdu
                                      ? 'کنکشن میں مسئلہ ہے'
                                      : 'Connection Issue Detected')),
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: statusColor,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _helpfulHint(res, isUrdu),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: semantic.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isUrdu ? 'تفصیلی صورتحال' : 'Diagnostics Summary',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _StatusRow(
                    label: isUrdu ? 'سرور کی صورتحال' : 'Server Status',
                    value: _isChecking
                        ? (isUrdu ? 'چیک ہو رہا ہے...' : 'Checking...')
                        : (res?.serverReachable == true
                            ? (isUrdu ? 'چل رہا ہے' : 'Running')
                            : (isUrdu ? 'بند / ناقابل رسائی' : 'Not Running')),
                    isOk: res?.serverReachable == true,
                  ),
                  _StatusRow(
                    label: isUrdu ? 'API کنکشن' : 'API Connection Status',
                    value: _isChecking
                        ? '...'
                        : (res?.apiAvailable == true
                            ? (isUrdu ? 'دستیاب' : 'Available')
                            : (isUrdu ? 'دستیاب نہیں' : 'Unavailable')),
                    isOk: res?.apiAvailable == true,
                  ),
                  _StatusRow(
                    label: isUrdu ? 'ڈیٹا بیس' : 'PostgreSQL Database',
                    value: _isChecking
                        ? '...'
                        : (res?.databaseConnected == true
                            ? (res?.databaseQuery != null
                                ? (isUrdu
                                    ? 'متصل (${res!.databaseQuery})'
                                    : 'Connected (${res!.databaseQuery})')
                                : (isUrdu ? 'متصل' : 'Connected'))
                            : (isUrdu ? 'منقطع' : 'Disconnected')),
                    isOk: res?.databaseConnected == true,
                  ),
                  _StatusRow(
                    label: isUrdu ? 'ماحول اور اپ ٹائم' : 'Environment / Uptime',
                    value: res?.environment != null
                        ? (res?.uptimeSeconds != null
                            ? '${res!.environment} · ${res.uptimeSeconds}s'
                            : res!.environment!)
                        : '—',
                    isOk: null,
                    ltrValue: true,
                  ),
                  _StatusRow(
                    label: isUrdu ? 'آخری کامیاب رابطہ' : 'Last Successful Connection',
                    value: lastOk != null
                        ? _timeFormat.format(lastOk.toLocal())
                        : (isUrdu ? 'ابھی تک نہیں' : 'Never'),
                    isOk: lastOk != null ? true : null,
                    ltrValue: lastOk != null,
                  ),
                  _StatusRow(
                    label: isUrdu ? 'موجودہ API یو آر ایل' : 'Current API Base URL',
                    value: _client.baseUrl,
                    isOk: null,
                    ltrValue: true,
                    showDivider: false,
                  ),
                ],
              ),
            ),
            if (res != null && !res.isHealthy && res.message.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              AppCard(
                borderRadius: 16,
                backgroundColor: semantic.surfaceSubtle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isUrdu ? 'تکنیکی پیغام' : 'Technical Detail',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        res.message,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: isUrdu ? 'کنکشن دوبارہ چیک کریں' : 'Retry Connection',
              icon: Icons.refresh_rounded,
              isLoading: _isChecking,
              onPressed: _isChecking ? null : _runCheck,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    required this.isOk,
    this.ltrValue = false,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final bool? isOk;
  final bool ltrValue;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = context.semanticColors;
    final valueColor = isOk == null
        ? semantic.textPrimary
        : (isOk! ? semantic.success : semantic.error);

    final valueWidget = Text(
      value,
      textAlign: TextAlign.end,
      style: theme.textTheme.bodySmall?.copyWith(
        color: valueColor,
        fontWeight: FontWeight.w700,
      ),
    );

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: semantic.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: ltrValue
                    ? Directionality(
                        textDirection: TextDirection.ltr,
                        child: valueWidget,
                      )
                    : valueWidget,
              ),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: semantic.border),
      ],
    );
  }
}
