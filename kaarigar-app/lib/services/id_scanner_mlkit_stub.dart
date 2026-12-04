import 'dart:typed_data';

/// Web/unsupported-platform stub for on-device ML Kit text recognition.
class PlatformMlKitRecognizer {
  bool get isSupported => false;

  Future<String?> recognizeText({
    required Uint8List imageBytes,
    String? fileName,
    String? imagePath,
  }) async {
    return null;
  }

  Future<void> dispose() async {}
}
