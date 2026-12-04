import 'dart:async';
import 'package:flutter/material.dart';
import '../storage/secure_storage_service.dart';

/// Pure-Flutter English / Urdu localization state (supports RTL + persisted choice).
class LocaleProvider extends ChangeNotifier {
  LocaleProvider([this._storage]);

  final SecureStorageService? _storage;
  bool _isUrdu = false;

  bool get isUrdu => _isUrdu;
  Locale get locale =>
      _isUrdu ? const Locale('ur', 'PK') : const Locale('en', 'US');
  TextDirection get textDirection =>
      _isUrdu ? TextDirection.rtl : TextDirection.ltr;

  Future<void> loadSavedLanguage() async {
    final saved = await _storage?.readLanguage();
    if (saved == 'ur' && !_isUrdu) {
      _isUrdu = true;
      notifyListeners();
    } else if (saved == 'en' && _isUrdu) {
      _isUrdu = false;
      notifyListeners();
    }
  }

  void setUrdu(bool urdu) {
    if (_isUrdu == urdu) return;
    _isUrdu = urdu;
    unawaited(_storage?.saveLanguage(urdu ? 'ur' : 'en'));
    notifyListeners();
  }

  void toggle() => setUrdu(!_isUrdu);

  /// Translates key UI copy between English and Urdu.
  String t(String en, String ur) => _isUrdu ? ur : en;
}
