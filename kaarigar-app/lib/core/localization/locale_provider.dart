import 'package:flutter/material.dart';

/// Pure-Flutter English / Urdu localization state (supports RTL on Urdu screens).
class LocaleProvider extends ChangeNotifier {
  bool _isUrdu = false;

  bool get isUrdu => _isUrdu;
  Locale get locale => _isUrdu ? const Locale('ur', 'PK') : const Locale('en', 'US');
  TextDirection get textDirection => _isUrdu ? TextDirection.rtl : TextDirection.ltr;

  void setUrdu(bool urdu) {
    if (_isUrdu == urdu) return;
    _isUrdu = urdu;
    notifyListeners();
  }

  void toggle() => setUrdu(!_isUrdu);

  /// Translates key UI copy between English and Urdu.
  String t(String en, String ur) => _isUrdu ? ur : en;
}
