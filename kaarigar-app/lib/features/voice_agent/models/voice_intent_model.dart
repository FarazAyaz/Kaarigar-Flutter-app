import '../../../core/constants/app_constants.dart';

enum VoiceLocale {
  english('en-US', 'en_US', 'English', 'Speak in English, e.g. "Plumber in G-10 tomorrow at 11am"'),
  urdu('ur-PK', 'ur_PK', 'اردو', 'اردو میں بولیں، مثلاً "کل صبح 11 بجے G-10 میں پلمبر چاہیے"');

  const VoiceLocale(this.bcp47, this.sttId, this.label, this.sampleHint);

  final String bcp47;
  final String sttId;
  final String label;
  final String sampleHint;
}

class VoiceBookingIntent {
  const VoiceBookingIntent({
    this.category,
    this.area,
    this.scheduledDate,
    this.description,
    this.intent = 'search',
    required this.confidence,
    required this.lowConfidence,
    required this.replyText,
    required this.transcript,
    required this.locale,
    this.source = 'fallback',
  });

  final ServiceCategory? category;
  final String? area;
  final DateTime? scheduledDate;
  final String? description;
  final String intent; // book | search | diagnose
  final double confidence;
  final bool lowConfidence;
  final String replyText;
  final String transcript;
  final String locale;
  final String source;

  bool get hasAnyFilter =>
      category != null || (area != null && area!.trim().isNotEmpty);

  VoiceBookingIntent copyWith({
    ServiceCategory? category,
    bool clearCategory = false,
    String? area,
    bool clearArea = false,
    DateTime? scheduledDate,
    bool clearDate = false,
    String? description,
    double? confidence,
    bool? lowConfidence,
    String? replyText,
  }) {
    return VoiceBookingIntent(
      category: clearCategory ? null : (category ?? this.category),
      area: clearArea ? null : (area ?? this.area),
      scheduledDate: clearDate ? null : (scheduledDate ?? this.scheduledDate),
      description: description ?? this.description,
      intent: intent,
      confidence: confidence ?? this.confidence,
      lowConfidence: lowConfidence ?? this.lowConfidence,
      replyText: replyText ?? this.replyText,
      transcript: transcript,
      locale: locale,
      source: source,
    );
  }

  BookingPrefill toBookingPrefill() {
    return BookingPrefill(
      category: category,
      area: area,
      scheduledDate: scheduledDate,
      description: description ?? transcript,
    );
  }

  factory VoiceBookingIntent.fromJson(Map<String, dynamic> json) {
    final parsedDate = json['date'] is String
        ? DateTime.tryParse(json['date'] as String)?.toLocal()
        : null;
    final conf = (json['confidence'] as num?)?.toDouble() ?? 0.5;
    final lowConf = json['lowConfidence'] == true || conf < 0.65;

    return VoiceBookingIntent(
      category: ServiceCategory.fromApi(json['category']?.toString()),
      area: (json['area']?.toString().trim().isNotEmpty ?? false)
          ? json['area'].toString().trim()
          : null,
      scheduledDate: parsedDate,
      description: (json['description']?.toString().trim().isNotEmpty ?? false)
          ? json['description'].toString().trim()
          : null,
      intent: json['intent']?.toString() ?? 'search',
      confidence: conf.clamp(0.0, 1.0),
      lowConfidence: lowConf,
      replyText: json['replyText']?.toString() ??
          'Please confirm the extracted booking details.',
      transcript: json['transcript']?.toString() ?? '',
      locale: json['locale']?.toString() ?? 'en-US',
      source: json['source']?.toString() ?? 'fallback',
    );
  }
}

/// Holds voice-extracted booking details to pre-fill [BookingFormScreen].
class BookingPrefill {
  const BookingPrefill({
    this.category,
    this.area,
    this.scheduledDate,
    this.description,
  });

  final ServiceCategory? category;
  final String? area;
  final DateTime? scheduledDate;
  final String? description;
}
