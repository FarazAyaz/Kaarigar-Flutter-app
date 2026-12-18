import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'web_storage_stub.dart' if (dart.library.js_interop) 'web_storage_web.dart'
    as web_storage;

/// Encrypted key-value storage wrapper for JWT tokens, onboarding state, and theme preference.
/// On Flutter Web (Chrome), also mirrors keys in browser localStorage so sessions
/// survive page reloads even if WebCrypto fails to unwrap keys across refreshes.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  String? _cachedToken;

  static const _keyToken = 'kaarigar_jwt_token';
  static const _keyRole = 'kaarigar_user_role';
  static const _keyTheme = 'kaarigar_theme_mode';
  static const _keyLanguage = 'kaarigar_language_pref';
  static const _keyOnboardingSeen = 'kaarigar_onboarding_seen';

  Future<void> _writeValue(String key, String value) async {
    if (kIsWeb) {
      web_storage.writeWebStorageItem(key, value);
    }
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {}
  }

  Future<String?> _readValue(String key) async {
    if (kIsWeb) {
      final webVal = web_storage.readWebStorageItem(key);
      if (webVal != null && webVal.isNotEmpty) {
        return webVal;
      }
    }
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteValue(String key) async {
    if (kIsWeb) {
      web_storage.removeWebStorageItem(key);
    }
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }

  Future<void> saveToken(String token) async {
    final trimmed = token.trim();
    _cachedToken = trimmed.isEmpty ? null : trimmed;
    if (_cachedToken == null) {
      await deleteToken();
      return;
    }
    await _writeValue(_keyToken, _cachedToken!);
  }

  Future<String?> readToken() async {
    final stored = await _readValue(_keyToken);
    if (stored != null && stored.trim().isNotEmpty) {
      _cachedToken = stored.trim();
      return _cachedToken;
    }
    return _cachedToken;
  }

  Future<void> deleteToken() async {
    _cachedToken = null;
    await _deleteValue(_keyToken);
  }

  Future<void> saveUserRole(String role) async {
    await _writeValue(_keyRole, role);
  }

  Future<String?> readUserRole() async {
    return _readValue(_keyRole);
  }

  Future<void> clearAuth() async {
    _cachedToken = null;
    await Future.wait([
      _deleteValue(_keyToken),
      _deleteValue(_keyRole),
    ]);
  }

  Future<void> saveOnboardingSeen(bool seen) async {
    await _writeValue(_keyOnboardingSeen, seen ? 'true' : 'false');
  }

  Future<bool> readOnboardingSeen() async {
    return (await _readValue(_keyOnboardingSeen)) == 'true';
  }

  Future<void> saveThemeMode(String mode) async {
    await _writeValue(_keyTheme, mode);
  }

  Future<String?> readThemeMode() async {
    return _readValue(_keyTheme);
  }

  Future<void> saveLanguage(String lang) async {
    await _writeValue(_keyLanguage, lang);
  }

  Future<String?> readLanguage() async {
    return _readValue(_keyLanguage);
  }
}
