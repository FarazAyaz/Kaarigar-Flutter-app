import 'dart:js_interop';

@JS('window.localStorage.getItem')
external String? _getItem(String key);

@JS('window.localStorage.setItem')
external void _setItem(String key, String value);

@JS('window.localStorage.removeItem')
external void _removeItem(String key);

/// Simple browser localStorage helpers for Flutter Web so JWT sessions
/// survive page reloads reliably across Chrome restarts/refreshes.
String? readWebStorageItem(String key) {
  try {
    return _getItem(key);
  } catch (_) {
    return null;
  }
}

void writeWebStorageItem(String key, String value) {
  try {
    _setItem(key, value);
  } catch (_) {}
}

void removeWebStorageItem(String key) {
  try {
    _removeItem(key);
  } catch (_) {}
}
