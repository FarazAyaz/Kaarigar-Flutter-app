import 'dart:io';
import 'dart:typed_data';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

/// On-device ML Kit text recognizer for Android and iOS.
class PlatformMlKitRecognizer {
  TextRecognizer? _recognizer;

  bool get isSupported => Platform.isAndroid || Platform.isIOS;

  TextRecognizer get _instance =>
      _recognizer ??= TextRecognizer(script: TextRecognitionScript.latin);

  Future<String?> recognizeText({
    required Uint8List imageBytes,
    String? fileName,
    String? imagePath,
  }) async {
    if (!isSupported) return null;

    File? tempFile;
    try {
      String pathToProcess;
      if (imagePath != null &&
          imagePath.trim().isNotEmpty &&
          await File(imagePath).exists()) {
        pathToProcess = imagePath;
      } else {
        final tempDir = await getTemporaryDirectory();
        final ext = (fileName != null && fileName.contains('.'))
            ? fileName.split('.').last.toLowerCase()
            : 'jpg';
        final safeExt = (ext == 'png' || ext == 'jpeg' || ext == 'jpg')
            ? ext
            : 'jpg';
        tempFile = File(
          '${tempDir.path}${Platform.pathSeparator}kaarigar_cnic_${DateTime.now().millisecondsSinceEpoch}.$safeExt',
        );
        await tempFile.writeAsBytes(imageBytes, flush: true);
        pathToProcess = tempFile.path;
      }

      final inputImage = InputImage.fromFilePath(pathToProcess);
      final recognized = await _instance.processImage(inputImage);
      final text = recognized.text.trim();
      return text.isEmpty ? null : text;
    } finally {
      if (tempFile != null) {
        try {
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {
          // Ignore temporary file cleanup errors.
        }
      }
    }
  }

  Future<void> dispose() async {
    await _recognizer?.close();
    _recognizer = null;
  }
}
