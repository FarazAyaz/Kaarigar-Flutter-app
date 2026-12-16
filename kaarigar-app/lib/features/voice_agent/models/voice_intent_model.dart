import '../../../core/constants/app_constants.dart';
import '../../customer/models/public_worker_model.dart';

enum VoiceLocale {
  english(
    'en-US',
    'en_US',
    'English',
    'Speak in English, e.g. "Plumber in G-10 tomorrow at 11am"',
  ),
  urdu(
    'ur-PK',
    'ur_PK',
    'اردو',
    'اردو میں بولیں، مثلاً "مجھے G-10 میں الیکٹریشن چاہیے" یا "میری بکنگ کہاں تک پہنچی؟"',
  );

  const VoiceLocale(this.bcp47, this.sttId, this.label, this.sampleHint);

  final String bcp47;
  final String sttId;
  final String label;
  final String sampleHint;
}

class VoiceChatMessage {
  const VoiceChatMessage({
    required this.role,
    required this.text,
    this.timestamp,
  });

  final String role; // 'user' | 'assistant'
  final String text;
  final DateTime? timestamp;

  bool get isUser => role == 'user';

  factory VoiceChatMessage.fromJson(Map<String, dynamic> json) {
    return VoiceChatMessage(
      role: json['role']?.toString() ?? 'assistant',
      text: json['text']?.toString() ?? '',
      timestamp: json['timestamp'] is String
          ? DateTime.tryParse(json['timestamp'] as String)?.toLocal()
          : null,
    );
  }
}

class VoiceWorkerMatch {
  const VoiceWorkerMatch({
    required this.id,
    required this.name,
    required this.category,
    required this.area,
    required this.rate,
    required this.avgRating,
    required this.reviewCount,
    required this.isAvailable,
    required this.isVerified,
    this.city = 'Islamabad',
    this.experienceYears = 0,
    this.skills = const [],
    this.workingHours = '',
  });

  final String id;
  final String name;
  final ServiceCategory? category;
  final String city;
  final String area;
  final int rate;
  final double avgRating;
  final int reviewCount;
  final bool isAvailable;
  final bool isVerified;
  final int experienceYears;
  final List<String> skills;
  final String workingHours;

  factory VoiceWorkerMatch.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    return VoiceWorkerMatch(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Kaarigar',
      category: ServiceCategory.fromApi(json['category']?.toString()),
      city: json['city']?.toString() ?? 'Islamabad',
      area: json['area']?.toString() ?? '',
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      avgRating: (json['avgRating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      isAvailable: json['isAvailable'] == true,
      isVerified: json['isVerified'] == true,
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      workingHours: json['workingHours']?.toString() ?? '',
    );
  }
}

class VoiceBookingSummary {
  const VoiceBookingSummary({
    required this.id,
    required this.category,
    required this.status,
    required this.description,
    required this.address,
    required this.agreedPrice,
    required this.workerName,
    required this.customerName,
    this.scheduledDate,
    this.etaMinutes,
    this.startCode,
  });

  final String id;
  final ServiceCategory? category;
  final BookingStatus status;
  final String description;
  final String address;
  final int agreedPrice;
  final String workerName;
  final String customerName;
  final DateTime? scheduledDate;
  final int? etaMinutes;
  final String? startCode;

  factory VoiceBookingSummary.fromJson(Map<String, dynamic> json) {
    return VoiceBookingSummary(
      id: json['id']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()),
      status: BookingStatus.fromApi(json['status']?.toString()),
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      agreedPrice: (json['agreedPrice'] as num?)?.toInt() ?? 0,
      workerName: json['workerName']?.toString() ?? 'Kaarigar',
      customerName: json['customerName']?.toString() ?? 'Customer',
      scheduledDate: json['scheduledDate'] is String
          ? DateTime.tryParse(json['scheduledDate'] as String)?.toLocal()
          : null,
      etaMinutes: (json['etaMinutes'] as num?)?.toInt(),
      startCode: json['startCode']?.toString(),
    );
  }
}

class VoicePendingAction {
  const VoicePendingAction({
    required this.type,
    required this.titleEn,
    required this.titleUr,
    required this.summaryEn,
    required this.summaryUr,
    required this.confirmLabelEn,
    required this.confirmLabelUr,
    required this.cancelLabelEn,
    required this.cancelLabelUr,
    required this.payload,
  });

  final String type; // create_booking | cancel_booking | update_availability
  final String titleEn;
  final String titleUr;
  final String summaryEn;
  final String summaryUr;
  final String confirmLabelEn;
  final String confirmLabelUr;
  final String cancelLabelEn;
  final String cancelLabelUr;
  final Map<String, dynamic> payload;

  String title(bool isUrdu) => isUrdu ? titleUr : titleEn;
  String summary(bool isUrdu) => isUrdu ? summaryUr : summaryEn;
  String confirmLabel(bool isUrdu) => isUrdu ? confirmLabelUr : confirmLabelEn;
  String cancelLabel(bool isUrdu) => isUrdu ? cancelLabelUr : cancelLabelEn;

  factory VoicePendingAction.fromJson(Map<String, dynamic> json) {
    return VoicePendingAction(
      type: json['type']?.toString() ?? '',
      titleEn: json['titleEn']?.toString() ?? 'Confirm Action',
      titleUr: json['titleUr']?.toString() ?? 'تصدیق کریں',
      summaryEn: json['summaryEn']?.toString() ?? '',
      summaryUr: json['summaryUr']?.toString() ?? '',
      confirmLabelEn: json['confirmLabelEn']?.toString() ?? 'Confirm',
      confirmLabelUr: json['confirmLabelUr']?.toString() ?? 'جی ہاں، تصدیق کریں',
      cancelLabelEn: json['cancelLabelEn']?.toString() ?? 'Cancel',
      cancelLabelUr: json['cancelLabelUr']?.toString() ?? 'نہیں، رہنے دیں',
      payload: json['payload'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['payload'] as Map<String, dynamic>)
          : const {},
    );
  }
}

class VoiceUiAction {
  const VoiceUiAction({
    required this.type,
    this.category,
    this.area,
    this.initialText,
    this.bookingId,
  });

  final String type; // open_diagnosis | open_bookings | open_search | open_worker_jobs | refresh_worker
  final ServiceCategory? category;
  final String? area;
  final String? initialText;
  final String? bookingId;

  factory VoiceUiAction.fromJson(Map<String, dynamic> json) {
    return VoiceUiAction(
      type: json['type']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()),
      area: json['area']?.toString(),
      initialText: json['initialText']?.toString(),
      bookingId: json['bookingId']?.toString(),
    );
  }
}

class VoiceConfirmOutcome {
  const VoiceConfirmOutcome({
    required this.sessionId,
    required this.executed,
    required this.cancelled,
    required this.actionType,
    required this.replyText,
    this.booking,
    this.uiAction,
    this.newAvailability,
  });

  final String sessionId;
  final bool executed;
  final bool cancelled;
  final String actionType;
  final String replyText;
  final VoiceBookingSummary? booking;
  final VoiceUiAction? uiAction;
  final bool? newAvailability;

  factory VoiceConfirmOutcome.fromJson(Map<String, dynamic> json) {
    final avail = json['availability'] is Map<String, dynamic>
        ? (json['availability'] as Map<String, dynamic>)['isAvailable'] as bool?
        : null;
    return VoiceConfirmOutcome(
      sessionId: json['sessionId']?.toString() ?? '',
      executed: json['executed'] == true,
      cancelled: json['cancelled'] == true,
      actionType: json['actionType']?.toString() ?? '',
      replyText: json['replyText']?.toString() ?? '',
      booking: json['booking'] is Map<String, dynamic>
          ? VoiceBookingSummary.fromJson(json['booking'] as Map<String, dynamic>)
          : null,
      uiAction: json['uiAction'] is Map<String, dynamic>
          ? VoiceUiAction.fromJson(json['uiAction'] as Map<String, dynamic>)
          : null,
      newAvailability: avail,
    );
  }
}

class VoiceBookingIntent {
  const VoiceBookingIntent({
    this.sessionId,
    this.role,
    this.category,
    this.city,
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
    this.toolUsed,
    this.needsFollowUp = false,
    this.quickReplies = const [],
    this.workers = const [],
    this.bookings = const [],
    this.diagnosis,
    this.priceEstimate,
    this.workerProfileSummary,
    this.pendingAction,
    this.uiAction,
    this.messages = const [],
  });

  final String? sessionId;
  final String? role;
  final ServiceCategory? category;
  final String? city;
  final String? area;
  final DateTime? scheduledDate;
  final String? description;
  final String intent;
  final double confidence;
  final bool lowConfidence;
  final String replyText;
  final String transcript;
  final String locale;
  final String source;
  final String? toolUsed;
  final bool needsFollowUp;
  final List<String> quickReplies;
  final List<VoiceWorkerMatch> workers;
  final List<VoiceBookingSummary> bookings;
  final AiDiagnosisModel? diagnosis;
  final FairPriceEstimateModel? priceEstimate;
  final Map<String, dynamic>? workerProfileSummary;
  final VoicePendingAction? pendingAction;
  final VoiceUiAction? uiAction;
  final List<VoiceChatMessage> messages;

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
    VoicePendingAction? pendingAction,
    bool clearPendingAction = false,
  }) {
    return VoiceBookingIntent(
      sessionId: sessionId,
      role: role,
      category: clearCategory ? null : (category ?? this.category),
      city: city,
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
      toolUsed: toolUsed,
      needsFollowUp: needsFollowUp,
      quickReplies: quickReplies,
      workers: workers,
      bookings: bookings,
      diagnosis: diagnosis,
      priceEstimate: priceEstimate,
      workerProfileSummary: workerProfileSummary,
      pendingAction: clearPendingAction
          ? null
          : (pendingAction ?? this.pendingAction),
      uiAction: uiAction,
      messages: messages,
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
    final hasRichServerMeta =
        json.containsKey('toolUsed') || json.containsKey('needsFollowUp');
    final lowConf = hasRichServerMeta
        ? json['lowConfidence'] == true
        : (json['lowConfidence'] == true || conf < 0.65);

    final rawWorkers = json['workers'] is List ? json['workers'] as List : const [];
    final rawBookings =
        json['bookings'] is List ? json['bookings'] as List : const [];
    final rawQuick =
        json['quickReplies'] is List ? json['quickReplies'] as List : const [];
    final rawMsgs =
        json['messages'] is List ? json['messages'] as List : const [];

    return VoiceBookingIntent(
      sessionId: json['sessionId']?.toString(),
      role: json['role']?.toString(),
      category: ServiceCategory.fromApi(json['category']?.toString()),
      city: (json['city']?.toString().trim().isNotEmpty ?? false)
          ? json['city'].toString().trim()
          : null,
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
      locale: json['locale']?.toString() ?? 'ur-PK',
      source: json['source']?.toString() ?? 'fallback',
      toolUsed: json['toolUsed']?.toString(),
      needsFollowUp: json['needsFollowUp'] == true,
      quickReplies: rawQuick
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      workers: rawWorkers
          .whereType<Map<String, dynamic>>()
          .map(VoiceWorkerMatch.fromJson)
          .toList(),
      bookings: rawBookings
          .whereType<Map<String, dynamic>>()
          .map(VoiceBookingSummary.fromJson)
          .toList(),
      diagnosis: json['diagnosis'] is Map<String, dynamic>
          ? AiDiagnosisModel.fromJson(
              json['diagnosis'] as Map<String, dynamic>,
            )
          : null,
      priceEstimate: json['priceEstimate'] is Map<String, dynamic>
          ? FairPriceEstimateModel.fromJson(
              json['priceEstimate'] as Map<String, dynamic>,
            )
          : null,
      workerProfileSummary: json['workerProfileSummary'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              json['workerProfileSummary'] as Map<String, dynamic>,
            )
          : null,
      pendingAction: json['pendingAction'] is Map<String, dynamic>
          ? VoicePendingAction.fromJson(
              json['pendingAction'] as Map<String, dynamic>,
            )
          : null,
      uiAction: json['uiAction'] is Map<String, dynamic>
          ? VoiceUiAction.fromJson(json['uiAction'] as Map<String, dynamic>)
          : null,
      messages: rawMsgs
          .whereType<Map<String, dynamic>>()
          .map(VoiceChatMessage.fromJson)
          .toList(),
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
