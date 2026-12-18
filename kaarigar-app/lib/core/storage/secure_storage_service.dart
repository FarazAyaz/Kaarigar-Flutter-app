import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Encrypted key-value storage wrapper for JWT tokens, onboarding state, and theme preference.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  // In-memory cache keeps the active session token available on Flutter Web
  // (Chrome) if browser WebCrypto/storage reads fail or throw mid-session.
  // Always cleared on deleteToken() / clearAuth().
  String? _cachedToken;

  static const _keyToken = 'kaarigar_jwt_token';
  static const _keyRole = 'kaarigar_user_role';
  static const _keyTheme = 'kaarigar_theme_mode';
  static const _keyLanguage = 'kaarigar_language_pref';
  static const _keyOnboardingSeen = 'kaarigar_onboarding_seen';

  Future<void> saveToken(String token) async {
    final trimmed = token.trim();
    _cachedToken = trimmed.isEmpty ? null : trimmed;
    try {
      await _storage.write(key: _keyToken, value: trimmed);
    } catch (_) {
      // Keep _cachedToken for the active session if WebCrypto storage is unavailable.
    }
  }

  Future<String?> readToken() async {
    try {
      final stored = await _storage.read(key: _keyToken);
      if (stored != null && stored.trim().isNotEmpty) {
        _cachedToken = stored.trim();
        return _cachedToken;
      }
    } catch (_) {
      // Fall back to the active in-memory session token on storage read errors.
    }
    return _cachedToken;
  }

  Future<void> deleteToken() async {
    _cachedToken = null;
    try {
      await _storage.delete(key: _keyToken);
    } catch (_) {}
  }

  Future<void> saveUserRole(String role) async {
    try {
      await _storage.write(key: _keyRole, value: role);
    } catch (_) {}
  }

  Future<String?> readUserRole() async {
    try {
      return await _storage.read(key: _keyRole);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAuth() async {
    await Future.wait([
      deleteToken(),
      _safeDelete(_keyRole),
    ]);
  }

  Future<void> saveOnboardingSeen(bool seen) async {
    try {
      await _storage.write(
        key: _keyOnboardingSeen,
        value: seen ? 'true' : 'false',
      );
    } catch (_) {}
  }

  Future<bool> readOnboardingSeen() async {
    try {
      return (await _storage.read(key: _keyOnboardingSeen)) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> saveThemeMode(String mode) async {
    try {
      await _storage.write(key: _keyTheme, value: mode);
    } catch (_) {}
  }

  Future<String?> readThemeMode() async {
    try {
      return await _storage.read(key: _keyTheme);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLanguage(String lang) async {
    try {
      await _storage.write(key: _keyLanguage, value: lang);
    } catch (_) {}
  }

  Future<String?> readLanguage() async {
    try {
      return await _storage.read(key: _keyLanguage);
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeDelete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }
}
