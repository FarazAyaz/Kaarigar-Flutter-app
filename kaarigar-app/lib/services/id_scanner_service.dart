import 'dart:typed_data';
import 'id_scanner_mlkit_stub.dart'
    if (dart.library.io) 'id_scanner_mlkit_io.dart';

enum ScanConfidenceLevel {
  high('High Confidence'),
  medium('Medium Confidence'),
  low('Low Confidence');

  const ScanConfidenceLevel(this.label);
  final String label;
}

/// Extracted fields returned by CNIC / ID OCR scanning.
class IdScanResult {
  const IdScanResult({
    this.cnicNumber,
    this.fullName,
    this.fatherOrHusbandName,
    this.gender,
    this.dateOfBirth,
    this.issueDate,
    this.expiryDate,
    this.address,
    this.rawText,
    this.confidence,
    this.cnicConfidence,
    this.nameConfidence,
    this.confidenceHint,
    this.ocrEngine,
    this.missingFields = const [],
    this.warnings = const [],
  });

  final String? cnicNumber;
  final String? fullName;
  final String? fatherOrHusbandName;
  final String? gender;
  final String? dateOfBirth;
  final String? issueDate;
  final String? expiryDate;
  final String? address;
  final String? rawText;
  final double? confidence;
  final double? cnicConfidence;
  final double? nameConfidence;
  final String? confidenceHint;
  final String? ocrEngine;
  final List<String> missingFields;
  final List<String> warnings;

  bool get hasCnic => cnicNumber != null && cnicNumber!.trim().isNotEmpty;
  bool get hasName => fullName != null && fullName!.trim().isNotEmpty;
  bool get hasFatherOrHusbandName =>
      fatherOrHusbandName != null && fatherOrHusbandName!.trim().isNotEmpty;
  bool get hasGender => gender != null && gender!.trim().isNotEmpty;
  bool get hasDateOfBirth =>
      dateOfBirth != null && dateOfBirth!.trim().isNotEmpty;
  bool get hasIssueDate => issueDate != null && issueDate!.trim().isNotEmpty;
  bool get hasExpiryDate => expiryDate != null && expiryDate!.trim().isNotEmpty;
  bool get hasAddress => address != null && address!.trim().isNotEmpty;
  bool get hasIdentityDetails => hasCnic || hasName;
  bool get hasRawText => rawText != null && rawText!.trim().isNotEmpty;

  factory IdScanResult.fromBackendJson(Map<String, dynamic> json) {
    String? clean(dynamic v) {
      final s = v?.toString().trim();
      return (s != null && s.isNotEmpty) ? s : null;
    }

    final rawMissing = json['missingFields'] is List
        ? (json['missingFields'] as List).map((e) => e.toString()).toList()
        : const <String>[];
    final rawWarnings = json['warnings'] is List
        ? (json['warnings'] as List).map((e) => e.toString()).toList()
        : const <String>[];

    return IdScanResult(
      cnicNumber: clean(json['cnicNumber']),
      fullName: clean(json['fullName']),
      fatherOrHusbandName: clean(json['fatherOrHusbandName']),
      gender: clean(json['gender']),
      dateOfBirth: clean(json['dateOfBirth']),
      issueDate: clean(json['issueDate']),
      expiryDate: clean(json['expiryDate']),
      address: clean(json['address']),
      rawText: json['rawText']?.toString() ?? '',
      confidence: (json['confidence'] as num?)?.toDouble(),
      confidenceHint: rawWarnings.isNotEmpty ? rawWarnings.first : null,
      ocrEngine: clean(json['ocrEngine']),
      missingFields: rawMissing,
      warnings: rawWarnings,
    );
  }

  ScanConfidenceLevel get confidenceLevel {
    final score = confidence ?? 0;
    if (score >= 0.80) return ScanConfidenceLevel.high;
    if (score >= 0.55) return ScanConfidenceLevel.medium;
    return ScanConfidenceLevel.low;
  }

  String get displayHint {
    if (confidenceHint != null && confidenceHint!.trim().isNotEmpty) {
      return confidenceHint!;
    }
    return switch (confidenceLevel) {
      ScanConfidenceLevel.high =>
        'High confidence extraction. Double-check the name and CNIC digits before submitting.',
      ScanConfidenceLevel.medium =>
        'Partial match detected. Please review and edit any missing or misread characters.',
      ScanConfidenceLevel.low =>
        'Low confidence scan. Use a brighter, sharper photo or edit the fields manually.',
    };
  }

  String toIdentityDetailsString() {
    final parts = <String>[];
    if (hasCnic) {
      parts.add('CNIC: ${cnicNumber!.trim()}');
    }
    if (hasName) {
      parts.add('Name: ${fullName!.trim()}');
    }
    return parts.join(' | ');
  }
}

/// Pure text parser for Pakistani NADRA CNIC cards (5-7-1 pattern + holder name).
class CnicTextParser {
  CnicTextParser._();

  /// Strict 5-7-1 Pakistani CNIC pattern: e.g. 61101-1234567-1
  static final RegExp strictCnicRegex = RegExp(r'^\d{5}-\d{7}-\d$');

  static final RegExp _formattedCnicRegex = RegExp(
    r'\b(\d{5})\s*[-–—]\s*(\d{7})\s*[-–—]\s*(\d)\b',
  );
  static final RegExp _spacedCnicRegex = RegExp(
    r'\b(\d{5})\s+(\d{7})\s+(\d)\b',
  );
  static final RegExp _compactCnicRegex = RegExp(r'\b(\d{5})(\d{7})(\d)\b');
  static final RegExp _ocrNoisyCnicRegex = RegExp(
    r'\b([0-9OoIlSsB]{5})\s*[-–—\s]\s*([0-9OoIlSsB]{7})\s*[-–—\s]\s*([0-9OoIlSsB])\b',
  );

  static final RegExp _nameLabelRegex = RegExp(
    r'^(?:full\s+|holder\s+)?name\b',
    caseSensitive: false,
  );

  static final RegExp _fatherLabelRegex = RegExp(
    r"^(?:father(?:'s|s)?|husband(?:'s|s)?|father\s*\/\s*husband)\s*(?:name)?\b|^(?:s\/o|d\/o|w\/o)\b",
    caseSensitive: false,
  );

  static final List<RegExp> _excludedLinePatterns = [
    RegExp(r'\bpakistan\b', caseSensitive: false),
    RegExp(r'\bislamic\b', caseSensitive: false),
    RegExp(r'\brepublic\b', caseSensitive: false),
    RegExp(r'\bnational\b', caseSensitive: false),
    RegExp(r'\bidentity\b', caseSensitive: false),
    RegExp(r'\bcard\b', caseSensitive: false),
    RegExp(r'\bnadra\b', caseSensitive: false),
    RegExp(r'\bfather\b', caseSensitive: false),
    RegExp(r'\bhusband\b', caseSensitive: false),
    RegExp(r'\bgender\b', caseSensitive: false),
    RegExp(r'\bmale\b', caseSensitive: false),
    RegExp(r'\bfemale\b', caseSensitive: false),
    RegExp(r'\bcountry\b', caseSensitive: false),
    RegExp(r'\bstay\b', caseSensitive: false),
    RegExp(r'\bdate\b', caseSensitive: false),
    RegExp(r'\bbirth\b', caseSensitive: false),
    RegExp(r'\bissue\b', caseSensitive: false),
    RegExp(r'\bexpiry\b', caseSensitive: false),
    RegExp(r'\bholder\b', caseSensitive: false),
    RegExp(r'\bsignature\b', caseSensitive: false),
    RegExp(r'\bnumber\b', caseSensitive: false),
    RegExp(r'\bcnic\b', caseSensitive: false),
    RegExp(r'\baddress\b', caseSensitive: false),
    RegExp(r'\bpresent\b', caseSensitive: false),
    RegExp(r'\bpermanent\b', caseSensitive: false),
    RegExp(r'\bregistrar\b', caseSensitive: false),
    RegExp(r'\bgeneral\b', caseSensitive: false),
  ];

  static String _cleanAsciiLine(String raw) {
    return raw
        .replaceAll(RegExp(r'[\u0600-\u06FF]+'), ' ')
        .replaceAll(RegExp(r'^[\s|:;.,\-_•*]+|[\s|:;.,\-_•*]+$'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  static String _fixOcrDigits(String raw) {
    return raw
        .replaceAll('O', '0')
        .replaceAll('o', '0')
        .replaceAll('I', '1')
        .replaceAll('l', '1')
        .replaceAll('S', '5')
        .replaceAll('s', '5')
        .replaceAll('B', '8');
  }

  static bool _isValidNameCandidate(String line) {
    final cleaned = line.trim();
    if (cleaned.length < 3 || cleaned.length > 50) return false;
    if (RegExp(r'\d').hasMatch(cleaned)) return false;
    if (!RegExp(r"^[A-Za-z][A-Za-z\s.'\-]{1,48}[A-Za-z]$").hasMatch(cleaned)) {
      return false;
    }
    for (final pattern in _excludedLinePatterns) {
      if (pattern.hasMatch(cleaned)) return false;
    }
    final words = cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty || words.length > 5) return false;
    return true;
  }

  static String _toTitleCase(String input) {
    return input
        .trim()
        .split(RegExp(r'\s+'))
        .map((word) {
          if (word.isEmpty) return '';
          if (word.length == 1) return word.toUpperCase();
          return '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}';
        })
        .join(' ');
  }

  /// Extracts CNIC number (5-7-1), holder name, and confidence hints from raw OCR text.
  static IdScanResult parse(String rawText) {
    final normalizedText = rawText.replaceAll('\r\n', '\n').trim();
    if (normalizedText.isEmpty) {
      return const IdScanResult(
        rawText: '',
        confidence: 0.0,
        confidenceHint:
            'No readable text detected. Try holding the CNIC flat in bright light.',
      );
    }

    // 1. Extract CNIC (5-7-1 pattern)
    String? cnicNumber;
    double cnicConfidence = 0.0;

    final formattedMatch = _formattedCnicRegex.firstMatch(normalizedText);
    if (formattedMatch != null) {
      cnicNumber =
          '${formattedMatch.group(1)}-${formattedMatch.group(2)}-${formattedMatch.group(3)}';
      cnicConfidence = 0.96;
    } else {
      final spacedMatch = _spacedCnicRegex.firstMatch(normalizedText);
      if (spacedMatch != null) {
        cnicNumber =
            '${spacedMatch.group(1)}-${spacedMatch.group(2)}-${spacedMatch.group(3)}';
        cnicConfidence = 0.85;
      } else {
        final compactMatch = _compactCnicRegex.firstMatch(normalizedText);
        if (compactMatch != null) {
          cnicNumber =
              '${compactMatch.group(1)}-${compactMatch.group(2)}-${compactMatch.group(3)}';
          cnicConfidence = 0.78;
        } else {
          final noisyMatch = _ocrNoisyCnicRegex.firstMatch(normalizedText);
          if (noisyMatch != null) {
            final rawJoined =
                '${noisyMatch.group(1)!}${noisyMatch.group(2)!}${noisyMatch.group(3)!}';
            final realDigits = RegExp(r'\d').allMatches(rawJoined).length;
            if (realDigits >= 9) {
              final p1 = _fixOcrDigits(noisyMatch.group(1)!);
              final p2 = _fixOcrDigits(noisyMatch.group(2)!);
              final p3 = _fixOcrDigits(noisyMatch.group(3)!);
              final candidate = '$p1-$p2-$p3';
              if (strictCnicRegex.hasMatch(candidate) &&
                  !candidate.startsWith('0')) {
                cnicNumber = candidate;
                cnicConfidence = 0.70;
              }
            }
          }
        }
      }
    }

    // 2. Extract Father/Husband Name first so it is never confused with Full Name
    String? fatherOrHusbandName;
    int fatherLabelIndex = -1;
    int fatherValueIndex = -1;

    final lines = normalizedText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    for (var i = 0; i < lines.length; i++) {
      final cleaned = _cleanAsciiLine(lines[i]);
      if (!_fatherLabelRegex.hasMatch(cleaned)) continue;
      fatherLabelIndex = i;
      final inlineVal = _cleanAsciiLine(cleaned.replaceFirst(_fatherLabelRegex, ' '));
      if (_isValidNameCandidate(inlineVal)) {
        fatherOrHusbandName = _toTitleCase(inlineVal);
        fatherValueIndex = i;
        break;
      }
      if (i + 1 < lines.length) {
        final nextClean = _cleanAsciiLine(lines[i + 1]);
        if (_isValidNameCandidate(nextClean)) {
          fatherOrHusbandName = _toTitleCase(nextClean);
          fatherValueIndex = i + 1;
          break;
        }
      }
    }

    // 3. Extract Holder Name (never from father/husband lines)
    String? fullName;
    double nameConfidence = 0.0;

    for (var i = 0; i < lines.length; i++) {
      if (i == fatherLabelIndex || i == fatherValueIndex) continue;
      final cleaned = _cleanAsciiLine(lines[i]);
      if (RegExp(r'\b(father|husband|s\/o|d\/o|w\/o)\b', caseSensitive: false)
          .hasMatch(cleaned)) {
        continue;
      }
      if (!_nameLabelRegex.hasMatch(cleaned)) continue;
      final inlineValue = _cleanAsciiLine(cleaned.replaceFirst(_nameLabelRegex, ' '));
      if (_isValidNameCandidate(inlineValue)) {
        fullName = _toTitleCase(inlineValue);
        nameConfidence = 0.90;
        break;
      }
      if (i + 1 < lines.length &&
          i + 1 != fatherLabelIndex &&
          i + 1 != fatherValueIndex) {
        final nextClean = _cleanAsciiLine(lines[i + 1]);
        if (_isValidNameCandidate(nextClean)) {
          fullName = _toTitleCase(nextClean);
          nameConfidence = 0.88;
          break;
        }
      }
    }

    // Fallback only before father/husband section
    if (fullName == null) {
      final stopIdx = fatherLabelIndex != -1 ? fatherLabelIndex : lines.length;
      for (var i = 0; i < stopIdx; i++) {
        final cleaned = _cleanAsciiLine(lines[i]);
        if (_isValidNameCandidate(cleaned) &&
            cleaned.split(RegExp(r'\s+')).length >= 2 &&
            _toTitleCase(cleaned) != fatherOrHusbandName) {
          fullName = _toTitleCase(cleaned);
          nameConfidence = 0.62;
          break;
        }
      }
    }

    // 4. Overall confidence + helpful guidance
    double overallConfidence;
    String hint;
    if (cnicNumber != null && fullName != null) {
      overallConfidence = ((cnicConfidence * 0.6) + (nameConfidence * 0.4));
      if (overallConfidence >= 0.82) {
        hint =
            'High confidence: both CNIC (5-7-1) and name were detected. Review and edit if needed.';
      } else {
        hint =
            'Medium confidence: both fields were detected, but please verify spelling and digits.';
      }
    } else if (cnicNumber != null) {
      overallConfidence = (cnicConfidence * 0.65).clamp(0.0, 0.72);
      hint =
          'CNIC number detected, but holder name could not be read clearly. Please type your full name.';
    } else if (fullName != null) {
      overallConfidence = (nameConfidence * 0.55).clamp(0.0, 0.54);
      hint =
          'Name detected, but the 5-7-1 CNIC number was not found. Please enter it manually or re-scan.';
    } else {
      overallConfidence = 0.22;
      hint =
          'Low confidence: text was read, but no 5-7-1 CNIC pattern or name matched. Please enter details manually.';
    }

    return IdScanResult(
      cnicNumber: cnicNumber,
      fullName: fullName,
      fatherOrHusbandName: fatherOrHusbandName,
      rawText: normalizedText,
      confidence: double.parse(overallConfidence.toStringAsFixed(2)),
      cnicConfidence:
          cnicConfidence > 0 ? double.parse(cnicConfidence.toStringAsFixed(2)) : null,
      nameConfidence:
          nameConfidence > 0 ? double.parse(nameConfidence.toStringAsFixed(2)) : null,
      confidenceHint: hint,
    );
  }

  /// Parses an existing `CNIC: 61101-1234567-1 | Name: Imran Ali` string back into parts.
  static ({String? cnic, String? name}) parseIdentityDetailsString(
    String identityDetails,
  ) {
    final cnicMatch = _formattedCnicRegex.firstMatch(identityDetails);
    final cnic = cnicMatch != null
        ? '${cnicMatch.group(1)}-${cnicMatch.group(2)}-${cnicMatch.group(3)}'
        : null;

    final nameMatch = RegExp(
      r'Name\s*:\s*([^|\n]+)',
      caseSensitive: false,
    ).firstMatch(identityDetails);
    final name = nameMatch?.group(1)?.trim();
    return (cnic: cnic, name: name != null && name.isNotEmpty ? name : null);
  }
}

/// Modular OCR interface for CNIC/ID document scanning.
abstract class IdScannerService {
  bool get isAvailable;

  String get statusHint;

  Future<IdScanResult?> scanIdDocument(
    Uint8List imageBytes, {
    String? fileName,
    String? imagePath,
  });

  Future<void> dispose() async {}
}

/// On-device Google ML Kit CNIC OCR implementation.
class MlKitIdScannerService implements IdScannerService {
  MlKitIdScannerService({PlatformMlKitRecognizer? recognizer})
      : _recognizer = recognizer ?? PlatformMlKitRecognizer();

  final PlatformMlKitRecognizer _recognizer;

  @override
  bool get isAvailable => _recognizer.isSupported;

  @override
  String get statusHint => isAvailable
      ? 'On-device ML Kit OCR ready — scan your CNIC to auto-fill Name and 5-7-1 CNIC number.'
      : 'On-device ML Kit OCR requires Android or iOS. You can still upload your CNIC photo and type details below.';

  @override
  Future<IdScanResult?> scanIdDocument(
    Uint8List imageBytes, {
    String? fileName,
    String? imagePath,
  }) async {
    if (!isAvailable) return null;
    final rawText = await _recognizer.recognizeText(
      imageBytes: imageBytes,
      fileName: fileName,
      imagePath: imagePath,
    );
    if (rawText == null || rawText.trim().isEmpty) {
      return const IdScanResult(
        rawText: '',
        confidence: 0.0,
        confidenceHint:
            'No text detected in this photo. Please try a clearer image or enter details manually.',
      );
    }
    return CnicTextParser.parse(rawText);
  }

  @override
  Future<void> dispose() => _recognizer.dispose();
}

/// Kept for tests and fallback environments where OCR is intentionally disabled.
class PlaceholderIdScannerService implements IdScannerService {
  const PlaceholderIdScannerService();

  @override
  bool get isAvailable => false;

  @override
  String get statusHint =>
      'Automatic CNIC OCR scanning is unavailable on this platform. Enter your CNIC details manually below.';

  @override
  Future<IdScanResult?> scanIdDocument(
    Uint8List imageBytes, {
    String? fileName,
    String? imagePath,
  }) async {
    return null;
  }

  @override
  Future<void> dispose() async {}
}
