import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppConfig {
  AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// True when the app was built/run with an explicit `--dart-define=API_BASE_URL=...`
  /// (for example, the dynamically detected laptop Wi-Fi IPv4 for multi-device LAN builds).
  static bool get hasCustomApiBaseUrl => _envBaseUrl.trim().isNotEmpty;

  /// Resolves the central backend API base URL for LAN builds, Android emulator, or desktop/web.
  static String get apiBaseUrl {
    final trimmed = _envBaseUrl.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.endsWith('/')
          ? trimmed.substring(0, trimmed.length - 1)
          : trimmed;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:5000';
    }
    return 'http://localhost:5000';
  }

  static const Duration connectTimeout = Duration(seconds: 15);
}

enum UserRole {
  customer('customer', 'Customer', 'صارف'),
  worker('worker', 'Worker', 'کاریگر'),
  admin('admin', 'Admin', 'ایڈمن');

  const UserRole(this.apiValue, this.label, this.urduLabel);
  final String apiValue;
  final String label;
  final String urduLabel;

  String localizedLabel(bool isUrdu) => isUrdu ? urduLabel : label;

  static UserRole? fromApi(String? value) {
    if (value == null) return null;
    for (final role in UserRole.values) {
      if (role.apiValue == value.toLowerCase()) return role;
    }
    return null;
  }
}

enum ServiceCategory {
  electrician(
    'electrician',
    'Electrician',
    'الیکٹریشن',
    Icons.bolt_rounded,
    AppColors.electricBg,
    AppColors.electricFg,
  ),
  plumber(
    'plumber',
    'Plumber',
    'پلمبر',
    Icons.water_drop_outlined,
    AppColors.plumberBg,
    AppColors.plumberFg,
  ),
  ac(
    'ac',
    'AC Tech',
    'ایئر کنڈیشنر',
    Icons.ac_unit_rounded,
    AppColors.acBg,
    AppColors.acFg,
  ),
  carpenter(
    'carpenter',
    'Carpenter',
    'کارپینٹر',
    Icons.carpenter_outlined,
    AppColors.carpenterBg,
    AppColors.carpenterFg,
  ),
  mechanic(
    'mechanic',
    'Mechanic',
    'مکینک',
    Icons.directions_car_outlined,
    AppColors.mechanicBg,
    AppColors.mechanicFg,
  ),
  painter(
    'painter',
    'Painter',
    'پینٹر',
    Icons.format_paint_outlined,
    AppColors.painterBg,
    AppColors.painterFg,
  );

  const ServiceCategory(
    this.apiValue,
    this.label,
    this.urduLabel,
    this.icon,
    this.tileBg,
    this.tileFg,
  );
  final String apiValue;
  final String label;
  final String urduLabel;
  final IconData icon;
  final Color tileBg;
  final Color tileFg;

  String localizedLabel(bool isUrdu) => isUrdu ? urduLabel : label;

  static ServiceCategory? fromApi(String? value) {
    if (value == null) return null;
    for (final cat in ServiceCategory.values) {
      if (cat.apiValue == value.toLowerCase()) return cat;
    }
    return null;
  }
}

enum BookingStatus {
  pending('pending', 'Pending', 'زیر التواء'),
  accepted('accepted', 'Accepted', 'قبول شدہ'),
  onTheWay('on_the_way', 'On the way', 'راستے میں'),
  inProgress('in_progress', 'In progress', 'کام جاری'),
  completed('completed', 'Completed', 'مکمل'),
  declined('declined', 'Declined', 'مسترد'),
  cancelled('cancelled', 'Cancelled', 'منسوخ'),
  expired('expired', 'Expired', 'ختم شدہ');

  const BookingStatus(this.apiValue, this.label, this.urduLabel);
  final String apiValue;
  final String label;
  final String urduLabel;

  String localizedLabel(bool isUrdu) => isUrdu ? urduLabel : label;

  bool get isActive =>
      this == BookingStatus.pending ||
      this == BookingStatus.accepted ||
      this == BookingStatus.onTheWay ||
      this == BookingStatus.inProgress;

  bool get isWorkerBusyState =>
      this == BookingStatus.accepted ||
      this == BookingStatus.onTheWay ||
      this == BookingStatus.inProgress;

  static BookingStatus fromApi(String? value) {
    if (value == null) return BookingStatus.pending;
    for (final status in BookingStatus.values) {
      if (status.apiValue == value.toLowerCase()) return status;
    }
    return BookingStatus.pending;
  }
}

enum BookingUrgency {
  now('now', 'Right now', 'ابھی'),
  today('today', 'Today', 'آج'),
  scheduled('scheduled', 'Pick time', 'وقت منتخب کریں');

  const BookingUrgency(this.apiValue, this.label, this.urduLabel);
  final String apiValue;
  final String label;
  final String urduLabel;

  String localizedLabel(bool isUrdu) => isUrdu ? urduLabel : label;

  static BookingUrgency fromApi(String? value) {
    if (value == null) return BookingUrgency.scheduled;
    for (final u in BookingUrgency.values) {
      if (u.apiValue == value.toLowerCase()) return u;
    }
    return BookingUrgency.scheduled;
  }
}

class AppConstants {
  AppConstants._();

  static const String appName = 'Kaarigar';
  static const String tagline = 'Verified Home Services · Islamabad & Rawalpindi';

  static String localizedTagline(bool isUrdu) => isUrdu
      ? 'تصدیق شدہ گھریلو سروسز · اسلام آباد اور راولپنڈی'
      : tagline;

  static const List<String> serviceAreas = [
    'G-10',
    'G-11',
    'F-8',
    'I-8',
    'Saddar',
    'Bahria Town',
    'Satellite Town',
    'DHA',
  ];
}
