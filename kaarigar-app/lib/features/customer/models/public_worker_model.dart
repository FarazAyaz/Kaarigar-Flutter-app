import '../../../core/constants/app_constants.dart';

class PublicWorkerModel {
  const PublicWorkerModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.phone,
    required this.category,
    required this.skills,
    required this.rate,
    required this.area,
    required this.bio,
    required this.isVerified,
    required this.avgRating,
    required this.reviewCount,
    this.completedJobs = 0,
    this.isAvailable = true,
    this.experienceYears = 0,
    this.distanceKm,
    this.etaMinutes,
    this.onTimePercent,
    this.trustScore = 80,
    this.aiReviewSummary,
    this.profilePhotoUrl,
    this.workPhotoUrls = const [],
  });

  final String id;
  final String userId;
  final String name;
  final String phone;
  final ServiceCategory category;
  final List<String> skills;
  final int rate;
  final String area;
  final String bio;
  final bool isVerified;
  final double avgRating;
  final int reviewCount;
  final int completedJobs;
  final bool isAvailable;
  final int experienceYears;
  final double? distanceKm;
  final int? etaMinutes;
  final int? onTimePercent;
  final int trustScore;
  final String? aiReviewSummary;
  final String? profilePhotoUrl;
  final List<String> workPhotoUrls;

  factory PublicWorkerModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawSkills = json['skills'];
    final rawWorkPhotos = json['workPhotoUrls'];

    return PublicWorkerModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? user['id']?.toString() ?? '',
      name: user['name']?.toString() ?? json['name']?.toString() ?? 'Kaarigar Pro',
      phone: user['phone']?.toString() ?? json['phone']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      rate: (json['rate'] as num?)?.toInt() ??
          (json['startingPrice'] as num?)?.toInt() ??
          0,
      area: json['area']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      isVerified: json['isVerified'] == true,
      avgRating: (json['avgRating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      completedJobs: (json['jobsCompleted'] as num?)?.toInt() ??
          (json['completedJobs'] as num?)?.toInt() ??
          0,
      isAvailable: json['isAvailable'] != false,
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      etaMinutes: (json['etaMinutes'] as num?)?.toInt(),
      onTimePercent: (json['onTimePercent'] as num?)?.toInt(),
      trustScore: (json['trustScore'] as num?)?.toInt() ?? 80,
      aiReviewSummary: json['aiReviewSummary'] as String?,
      profilePhotoUrl: json['profilePhotoUrl'] as String?,
      workPhotoUrls: rawWorkPhotos is List
          ? rawWorkPhotos.map((e) => e.toString()).toList()
          : const [],
    );
  }
}

class WorkerReviewModel {
  const WorkerReviewModel({
    required this.id,
    required this.rating,
    required this.comment,
    required this.customerName,
    required this.createdAt,
    this.qualityRating,
    this.punctualityRating,
    this.priceRating,
    this.behaviourRating,
    this.tags = const [],
    this.voiceUrl,
    this.voiceTranscript,
  });

  final String id;
  final int rating;
  final String comment;
  final String customerName;
  final DateTime createdAt;
  final int? qualityRating;
  final int? punctualityRating;
  final int? priceRating;
  final int? behaviourRating;
  final List<String> tags;
  final String? voiceUrl;
  final String? voiceTranscript;

  factory WorkerReviewModel.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] is Map<String, dynamic>
        ? json['customer'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawTags = json['tags'];
    return WorkerReviewModel(
      id: json['id']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      customerName: customer['name']?.toString() ?? 'Customer',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      qualityRating: (json['qualityRating'] as num?)?.toInt(),
      punctualityRating: (json['punctualityRating'] as num?)?.toInt(),
      priceRating: (json['priceRating'] as num?)?.toInt(),
      behaviourRating: (json['behaviourRating'] as num?)?.toInt(),
      tags: rawTags is List ? rawTags.map((e) => e.toString()).toList() : const [],
      voiceUrl: json['voiceUrl'] as String?,
      voiceTranscript: json['voiceTranscript'] as String?,
    );
  }
}

class WorkerDetailModel {
  const WorkerDetailModel({
    required this.worker,
    required this.reviews,
  });

  final PublicWorkerModel worker;
  final List<WorkerReviewModel> reviews;

  factory WorkerDetailModel.fromJson(Map<String, dynamic> json) {
    final rawReviews = json['reviews'];
    return WorkerDetailModel(
      worker: PublicWorkerModel.fromJson(json),
      reviews: rawReviews is List
          ? rawReviews
              .whereType<Map<String, dynamic>>()
              .map(WorkerReviewModel.fromJson)
              .toList()
          : const [],
    );
  }
}

class DiagnosisSafetyAlert {
  const DiagnosisSafetyAlert({
    this.isDangerous = false,
    this.level = 'none',
    this.hazardType,
    this.titleEn,
    this.titleUr,
    this.warningEn,
    this.warningUr,
    this.immediateStepsEn = const [],
    this.immediateStepsUr = const [],
    this.emergencyNumbers = const [],
  });

  final bool isDangerous;
  final String level;
  final String? hazardType;
  final String? titleEn;
  final String? titleUr;
  final String? warningEn;
  final String? warningUr;
  final List<String> immediateStepsEn;
  final List<String> immediateStepsUr;
  final List<String> emergencyNumbers;

  String localizedTitle(bool isUrdu) =>
      isUrdu ? (titleUr ?? titleEn ?? '') : (titleEn ?? titleUr ?? '');

  String localizedWarning(bool isUrdu) =>
      isUrdu ? (warningUr ?? warningEn ?? '') : (warningEn ?? warningUr ?? '');

  List<String> localizedSteps(bool isUrdu) => isUrdu
      ? (immediateStepsUr.isNotEmpty ? immediateStepsUr : immediateStepsEn)
      : (immediateStepsEn.isNotEmpty ? immediateStepsEn : immediateStepsUr);

  factory DiagnosisSafetyAlert.fromJson(Map<String, dynamic> json) {
    List<String> toList(dynamic raw) => raw is List
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const [];

    return DiagnosisSafetyAlert(
      isDangerous: json['isDangerous'] == true,
      level: json['level']?.toString() ?? 'none',
      hazardType: json['hazardType']?.toString(),
      titleEn: json['titleEn']?.toString(),
      titleUr: json['titleUr']?.toString(),
      warningEn: json['warningEn']?.toString(),
      warningUr: json['warningUr']?.toString(),
      immediateStepsEn: toList(json['immediateStepsEn']),
      immediateStepsUr: toList(json['immediateStepsUr']),
      emergencyNumbers: toList(json['emergencyNumbers']),
    );
  }
}

class DiagnosisFollowUpQuestion {
  const DiagnosisFollowUpQuestion({
    required this.questionEn,
    required this.questionUr,
    this.quickAnswersEn = const [],
    this.quickAnswersUr = const [],
  });

  final String questionEn;
  final String questionUr;
  final List<String> quickAnswersEn;
  final List<String> quickAnswersUr;

  String localizedQuestion(bool isUrdu) =>
      isUrdu && questionUr.isNotEmpty ? questionUr : questionEn;

  List<String> localizedQuickAnswers(bool isUrdu) => isUrdu
      ? (quickAnswersUr.isNotEmpty ? quickAnswersUr : quickAnswersEn)
      : (quickAnswersEn.isNotEmpty ? quickAnswersEn : quickAnswersUr);

  factory DiagnosisFollowUpQuestion.fromJson(Map<String, dynamic> json) {
    List<String> toList(dynamic raw) => raw is List
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const [];

    return DiagnosisFollowUpQuestion(
      questionEn: json['questionEn']?.toString() ?? '',
      questionUr: json['questionUr']?.toString() ?? '',
      quickAnswersEn: toList(json['quickAnswersEn']),
      quickAnswersUr: toList(json['quickAnswersUr']),
    );
  }
}

class AiDiagnosisModel {
  const AiDiagnosisModel({
    required this.issueTitle,
    required this.explanation,
    required this.urduBrief,
    required this.confidence,
    required this.category,
    required this.urgencySuggestion,
    required this.priceMin,
    required this.priceMax,
    required this.source,
    this.transcript,
    this.photoUrls = const [],
    this.issueTitleEn = '',
    this.issueTitleUr = '',
    this.summaryEn = '',
    this.summaryUr = '',
    this.possibleCausesEn = const [],
    this.possibleCausesUr = const [],
    this.safeBasicChecksEn = const [],
    this.safeBasicChecksUr = const [],
    this.professionalTasksEn = const [],
    this.professionalTasksUr = const [],
    this.requiresProfessionalInspection = true,
    this.needsFollowUp = false,
    this.followUpQuestions = const [],
    this.safetyAlert = const DiagnosisSafetyAlert(),
    this.disclaimerEn = '',
    this.disclaimerUr = '',
    this.usedFallback = false,
    this.fallbackNoticeEn,
    this.fallbackNoticeUr,
    this.detectedObject,
    this.visibleIssue,
    this.confidenceLevel = 'medium',
    this.suggestedServiceCategory,
    this.clarificationNeeded,
    this.clarificationNeededEn,
    this.clarificationNeededUr,
    this.visionStatus = 'not_requested',
    this.imageAnalyzed = false,
  });

  final String issueTitle;
  final String explanation;
  final String urduBrief;
  final double confidence;
  final ServiceCategory category;
  final BookingUrgency urgencySuggestion;
  final int priceMin;
  final int priceMax;
  final String source;
  final String? transcript;
  final List<String> photoUrls;

  // Rich AI Diagnosis fields
  final String issueTitleEn;
  final String issueTitleUr;
  final String summaryEn;
  final String summaryUr;
  final List<String> possibleCausesEn;
  final List<String> possibleCausesUr;
  final List<String> safeBasicChecksEn;
  final List<String> safeBasicChecksUr;
  final List<String> professionalTasksEn;
  final List<String> professionalTasksUr;
  final bool requiresProfessionalInspection;
  final bool needsFollowUp;
  final List<DiagnosisFollowUpQuestion> followUpQuestions;
  final DiagnosisSafetyAlert safetyAlert;
  final String disclaimerEn;
  final String disclaimerUr;
  final bool usedFallback;
  final String? fallbackNoticeEn;
  final String? fallbackNoticeUr;

  // Gemini Vision structured fields
  final String? detectedObject;
  final String? visibleIssue;
  final String confidenceLevel;
  final ServiceCategory? suggestedServiceCategory;
  final String? clarificationNeeded;
  final String? clarificationNeededEn;
  final String? clarificationNeededUr;
  final String visionStatus;
  final bool imageAnalyzed;

  bool get hasSuggestedCategory => suggestedServiceCategory != null;

  bool get hasVisionCard =>
      visionStatus != 'not_requested' ||
      (detectedObject != null && detectedObject!.isNotEmpty) ||
      (visibleIssue != null && visibleIssue!.isNotEmpty) ||
      (clarificationNeeded != null && clarificationNeeded!.isNotEmpty);

  String? localizedClarification(bool isUrdu) {
    if (isUrdu &&
        clarificationNeededUr != null &&
        clarificationNeededUr!.isNotEmpty) {
      return clarificationNeededUr;
    }
    if (!isUrdu &&
        clarificationNeededEn != null &&
        clarificationNeededEn!.isNotEmpty) {
      return clarificationNeededEn;
    }
    if (clarificationNeeded != null && clarificationNeeded!.isNotEmpty) {
      return clarificationNeeded;
    }
    return null;
  }

  String localizedTitle(bool isUrdu) {
    if (isUrdu && issueTitleUr.isNotEmpty) return issueTitleUr;
    if (!isUrdu && issueTitleEn.isNotEmpty) return issueTitleEn;
    return issueTitle;
  }

  String localizedSummary(bool isUrdu) {
    if (isUrdu && summaryUr.isNotEmpty) return summaryUr;
    if (!isUrdu && summaryEn.isNotEmpty) return summaryEn;
    return explanation;
  }

  List<String> localizedCauses(bool isUrdu) => isUrdu
      ? (possibleCausesUr.isNotEmpty ? possibleCausesUr : possibleCausesEn)
      : (possibleCausesEn.isNotEmpty ? possibleCausesEn : possibleCausesUr);

  List<String> localizedSafeChecks(bool isUrdu) => isUrdu
      ? (safeBasicChecksUr.isNotEmpty ? safeBasicChecksUr : safeBasicChecksEn)
      : (safeBasicChecksEn.isNotEmpty ? safeBasicChecksEn : safeBasicChecksUr);

  List<String> localizedProTasks(bool isUrdu) => isUrdu
      ? (professionalTasksUr.isNotEmpty
          ? professionalTasksUr
          : professionalTasksEn)
      : (professionalTasksEn.isNotEmpty
          ? professionalTasksEn
          : professionalTasksUr);

  String localizedDisclaimer(bool isUrdu) {
    if (isUrdu && disclaimerUr.isNotEmpty) return disclaimerUr;
    if (!isUrdu && disclaimerEn.isNotEmpty) return disclaimerEn;
    return isUrdu
        ? 'یہ صرف ابتدائی رہنمائی ہے، حتمی تشخیص نہیں۔ موقع پر مستند کاریگر سے معائنہ کروائیں۔'
        : 'Preliminary guidance only — not a guaranteed diagnosis. An in-person inspection by a qualified Kaarigar professional is recommended.';
  }

  String? localizedFallbackNotice(bool isUrdu) {
    if (!usedFallback) return null;
    if (isUrdu && fallbackNoticeUr != null && fallbackNoticeUr!.isNotEmpty) {
      return fallbackNoticeUr;
    }
    if (!isUrdu && fallbackNoticeEn != null && fallbackNoticeEn!.isNotEmpty) {
      return fallbackNoticeEn;
    }
    return isUrdu
        ? 'یہ رہنمائی رول بیسڈ سسٹم سے تیار کی گئی ہے (لائیو AI کلید سیٹ نہیں ہے)۔'
        : 'Generated using Kaarigar rule-based fallback (no live AI API key configured).';
  }

  AiDiagnosisModel copyWith({
    BookingUrgency? urgencySuggestion,
    String? transcript,
  }) {
    return AiDiagnosisModel(
      issueTitle: issueTitle,
      explanation: explanation,
      urduBrief: urduBrief,
      confidence: confidence,
      category: category,
      urgencySuggestion: urgencySuggestion ?? this.urgencySuggestion,
      priceMin: priceMin,
      priceMax: priceMax,
      source: source,
      transcript: transcript ?? this.transcript,
      photoUrls: photoUrls,
      issueTitleEn: issueTitleEn,
      issueTitleUr: issueTitleUr,
      summaryEn: summaryEn,
      summaryUr: summaryUr,
      possibleCausesEn: possibleCausesEn,
      possibleCausesUr: possibleCausesUr,
      safeBasicChecksEn: safeBasicChecksEn,
      safeBasicChecksUr: safeBasicChecksUr,
      professionalTasksEn: professionalTasksEn,
      professionalTasksUr: professionalTasksUr,
      requiresProfessionalInspection: requiresProfessionalInspection,
      needsFollowUp: needsFollowUp,
      followUpQuestions: followUpQuestions,
      safetyAlert: safetyAlert,
      disclaimerEn: disclaimerEn,
      disclaimerUr: disclaimerUr,
      usedFallback: usedFallback,
      fallbackNoticeEn: fallbackNoticeEn,
      fallbackNoticeUr: fallbackNoticeUr,
      detectedObject: detectedObject,
      visibleIssue: visibleIssue,
      confidenceLevel: confidenceLevel,
      suggestedServiceCategory: suggestedServiceCategory,
      clarificationNeeded: clarificationNeeded,
      clarificationNeededEn: clarificationNeededEn,
      clarificationNeededUr: clarificationNeededUr,
      visionStatus: visionStatus,
      imageAnalyzed: imageAnalyzed,
    );
  }

  factory AiDiagnosisModel.fromJson(Map<String, dynamic> json) {
    List<String> toList(dynamic raw) => raw is List
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const [];

    final rawPhotos = json['photoUrls'];
    final rawFollowUps = json['followUpQuestions'];
    final rawSafety = json['safetyAlert'];
    final sourceStr = json['source']?.toString() ?? 'fallback';
    final parsedCategory = ServiceCategory.fromApi(json['category']?.toString());
    final hasExplicitSuggested = json.containsKey('suggestedServiceCategory');
    final suggestedCat = hasExplicitSuggested
        ? ServiceCategory.fromApi(json['suggestedServiceCategory']?.toString())
        : parsedCategory;
    final confDouble = (json['confidence'] as num?)?.toDouble() ?? 0.75;
    final rawConfLevel = json['confidenceLevel']?.toString().trim().toLowerCase();
    final confLevel =
        (rawConfLevel == 'high' ||
                rawConfLevel == 'medium' ||
                rawConfLevel == 'low')
            ? rawConfLevel!
            : (confDouble >= 0.78
                ? 'high'
                : (confDouble < 0.5 ? 'low' : 'medium'));

    String? optStr(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return AiDiagnosisModel(
      issueTitle: json['issueTitle']?.toString() ?? 'Home repair issue',
      explanation: json['explanation']?.toString() ?? '',
      urduBrief: json['urduBrief']?.toString() ?? '',
      confidence: confDouble,
      category: suggestedCat ?? parsedCategory ?? ServiceCategory.electrician,
      urgencySuggestion:
          BookingUrgency.fromApi(json['urgencySuggestion']?.toString()),
      priceMin: (json['priceMin'] as num?)?.toInt() ?? 800,
      priceMax: (json['priceMax'] as num?)?.toInt() ?? 1500,
      source: sourceStr,
      transcript: json['transcript'] as String?,
      photoUrls: rawPhotos is List
          ? rawPhotos.map((e) => e.toString()).toList()
          : const [],
      issueTitleEn: json['issueTitleEn']?.toString() ?? '',
      issueTitleUr: json['issueTitleUr']?.toString() ?? '',
      summaryEn: json['summaryEn']?.toString() ?? '',
      summaryUr: json['summaryUr']?.toString() ?? '',
      possibleCausesEn: toList(json['possibleCausesEn']),
      possibleCausesUr: toList(json['possibleCausesUr']),
      safeBasicChecksEn: toList(json['safeBasicChecksEn']),
      safeBasicChecksUr: toList(json['safeBasicChecksUr']),
      professionalTasksEn: toList(json['professionalTasksEn']),
      professionalTasksUr: toList(json['professionalTasksUr']),
      requiresProfessionalInspection:
          json['requiresProfessionalInspection'] != false,
      needsFollowUp: json['needsFollowUp'] == true,
      followUpQuestions: rawFollowUps is List
          ? rawFollowUps
              .whereType<Map<String, dynamic>>()
              .map(DiagnosisFollowUpQuestion.fromJson)
              .toList()
          : const [],
      safetyAlert: rawSafety is Map<String, dynamic>
          ? DiagnosisSafetyAlert.fromJson(rawSafety)
          : const DiagnosisSafetyAlert(),
      disclaimerEn: json['disclaimerEn']?.toString() ?? '',
      disclaimerUr: json['disclaimerUr']?.toString() ?? '',
      usedFallback: json['usedFallback'] == true || sourceStr == 'fallback',
      fallbackNoticeEn: json['fallbackNoticeEn']?.toString(),
      fallbackNoticeUr: json['fallbackNoticeUr']?.toString(),
      detectedObject: optStr(json['detectedObject']),
      visibleIssue: optStr(json['visibleIssue']),
      confidenceLevel: confLevel,
      suggestedServiceCategory: suggestedCat,
      clarificationNeeded: optStr(json['clarificationNeeded']),
      clarificationNeededEn: optStr(json['clarificationNeededEn']),
      clarificationNeededUr: optStr(json['clarificationNeededUr']),
      visionStatus: optStr(json['visionStatus']) ?? 'not_requested',
      imageAnalyzed: json['imageAnalyzed'] == true,
    );
  }
}

class WorkerListResult {
  const WorkerListResult({
    required this.workers,
    required this.page,
    required this.total,
    required this.hasMore,
  });

  final List<PublicWorkerModel> workers;
  final int page;
  final int total;
  final bool hasMore;
}

class PriceCostRange {
  const PriceCostRange({
    required this.min,
    required this.max,
    this.noteEn = '',
    this.noteUr = '',
  });

  final int min;
  final int max;
  final String noteEn;
  final String noteUr;

  String localizedNote(bool isUrdu) =>
      isUrdu && noteUr.isNotEmpty ? noteUr : noteEn;

  factory PriceCostRange.fromJson(Map<String, dynamic> json) {
    return PriceCostRange(
      min: (json['min'] as num?)?.toInt() ?? 0,
      max: (json['max'] as num?)?.toInt() ?? 0,
      noteEn: json['noteEn']?.toString() ?? '',
      noteUr: json['noteUr']?.toString() ?? '',
    );
  }
}

class PriceFollowUpQuestion {
  const PriceFollowUpQuestion({
    required this.field,
    required this.questionEn,
    required this.questionUr,
    this.quickAnswersEn = const [],
    this.quickAnswersUr = const [],
  });

  final String field;
  final String questionEn;
  final String questionUr;
  final List<String> quickAnswersEn;
  final List<String> quickAnswersUr;

  String localizedQuestion(bool isUrdu) =>
      isUrdu && questionUr.isNotEmpty ? questionUr : questionEn;

  List<String> localizedQuickAnswers(bool isUrdu) => isUrdu
      ? (quickAnswersUr.isNotEmpty ? quickAnswersUr : quickAnswersEn)
      : (quickAnswersEn.isNotEmpty ? quickAnswersEn : quickAnswersUr);

  factory PriceFollowUpQuestion.fromJson(Map<String, dynamic> json) {
    List<String> toList(dynamic raw) => raw is List
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const [];

    return PriceFollowUpQuestion(
      field: json['field']?.toString() ?? 'details',
      questionEn: json['questionEn']?.toString() ?? '',
      questionUr: json['questionUr']?.toString() ?? '',
      quickAnswersEn: toList(json['quickAnswersEn']),
      quickAnswersUr: toList(json['quickAnswersUr']),
    );
  }
}

class PriceDataSummary {
  const PriceDataSummary({
    this.dataSource = 'configurable_baseline',
    this.workerRateCount = 0,
    this.areaWorkerCount = 0,
    this.completedBookingCount = 0,
    this.usesConfigurableBaseline = true,
  });

  final String dataSource;
  final int workerRateCount;
  final int areaWorkerCount;
  final int completedBookingCount;
  final bool usesConfigurableBaseline;

  factory PriceDataSummary.fromJson(Map<String, dynamic> json) {
    return PriceDataSummary(
      dataSource: json['dataSource']?.toString() ?? 'configurable_baseline',
      workerRateCount: (json['workerRateCount'] as num?)?.toInt() ?? 0,
      areaWorkerCount: (json['areaWorkerCount'] as num?)?.toInt() ?? 0,
      completedBookingCount:
          (json['completedBookingCount'] as num?)?.toInt() ?? 0,
      usesConfigurableBaseline: json['usesConfigurableBaseline'] == true,
    );
  }
}

class FairPriceEstimateModel {
  const FairPriceEstimateModel({
    required this.canEstimate,
    required this.currency,
    required this.category,
    this.city,
    this.area,
    this.complexity,
    this.minPrice,
    this.maxPrice,
    this.expectedRangeLabel,
    this.laborCost,
    this.materialCost,
    this.confidenceLevel = 'low',
    this.reliabilityNoticeEn = '',
    this.reliabilityNoticeUr = '',
    this.dataSummary = const PriceDataSummary(),
    this.assumptionsEn = const [],
    this.assumptionsUr = const [],
    this.priceFactorsEn = const [],
    this.priceFactorsUr = const [],
    this.needsFollowUp = false,
    this.followUpQuestions = const [],
    this.disclaimerEn = '',
    this.disclaimerUr = '',
  });

  final bool canEstimate;
  final String currency;
  final ServiceCategory category;
  final String? city;
  final String? area;
  final String? complexity;
  final int? minPrice;
  final int? maxPrice;
  final String? expectedRangeLabel;
  final PriceCostRange? laborCost;
  final PriceCostRange? materialCost;
  final String confidenceLevel; // high | medium | low
  final String reliabilityNoticeEn;
  final String reliabilityNoticeUr;
  final PriceDataSummary dataSummary;
  final List<String> assumptionsEn;
  final List<String> assumptionsUr;
  final List<String> priceFactorsEn;
  final List<String> priceFactorsUr;
  final bool needsFollowUp;
  final List<PriceFollowUpQuestion> followUpQuestions;
  final String disclaimerEn;
  final String disclaimerUr;

  String localizedReliabilityNotice(bool isUrdu) =>
      isUrdu && reliabilityNoticeUr.isNotEmpty
          ? reliabilityNoticeUr
          : reliabilityNoticeEn;

  List<String> localizedAssumptions(bool isUrdu) => isUrdu
      ? (assumptionsUr.isNotEmpty ? assumptionsUr : assumptionsEn)
      : (assumptionsEn.isNotEmpty ? assumptionsEn : assumptionsUr);

  List<String> localizedPriceFactors(bool isUrdu) => isUrdu
      ? (priceFactorsUr.isNotEmpty ? priceFactorsUr : priceFactorsEn)
      : (priceFactorsEn.isNotEmpty ? priceFactorsEn : priceFactorsUr);

  String localizedDisclaimer(bool isUrdu) {
    if (isUrdu && disclaimerUr.isNotEmpty) return disclaimerUr;
    if (!isUrdu && disclaimerEn.isNotEmpty) return disclaimerEn;
    return isUrdu
        ? 'یہ صرف ابتدائی اندازہ ہے — یہ کاریگر کی حتمی قیمت نہیں۔ اصل قیمت موقع پر معائنے کے بعد بدل سکتی ہے۔'
        : 'Preliminary estimate only — not a confirmed worker quotation. Actual price may change after on-site inspection.';
  }

  String localizedConfidenceLabel(bool isUrdu) {
    switch (confidenceLevel) {
      case 'high':
        return isUrdu ? 'زیادہ اعتماد' : 'High reliability';
      case 'medium':
        return isUrdu ? 'درمیانہ اعتماد' : 'Medium reliability';
      default:
        return isUrdu ? 'ابتدائی / کم اعتماد' : 'Low / preliminary';
    }
  }

  factory FairPriceEstimateModel.fromJson(Map<String, dynamic> json) {
    List<String> toList(dynamic raw) => raw is List
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const [];

    final rawFollowUps = json['followUpQuestions'];
    return FairPriceEstimateModel(
      canEstimate: json['canEstimate'] == true,
      currency: json['currency']?.toString() ?? 'PKR',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      city: json['city'] as String?,
      area: json['area'] as String?,
      complexity: json['complexity'] as String?,
      minPrice: (json['minPrice'] as num?)?.toInt(),
      maxPrice: (json['maxPrice'] as num?)?.toInt(),
      expectedRangeLabel: json['expectedRangeLabel'] as String?,
      laborCost: json['laborCost'] is Map<String, dynamic>
          ? PriceCostRange.fromJson(json['laborCost'] as Map<String, dynamic>)
          : null,
      materialCost: json['materialCost'] is Map<String, dynamic>
          ? PriceCostRange.fromJson(
              json['materialCost'] as Map<String, dynamic>,
            )
          : null,
      confidenceLevel: json['confidenceLevel']?.toString() ?? 'low',
      reliabilityNoticeEn: json['reliabilityNoticeEn']?.toString() ?? '',
      reliabilityNoticeUr: json['reliabilityNoticeUr']?.toString() ?? '',
      dataSummary: json['dataSummary'] is Map<String, dynamic>
          ? PriceDataSummary.fromJson(
              json['dataSummary'] as Map<String, dynamic>,
            )
          : const PriceDataSummary(),
      assumptionsEn: toList(json['assumptionsEn']),
      assumptionsUr: toList(json['assumptionsUr']),
      priceFactorsEn: toList(json['priceFactorsEn']),
      priceFactorsUr: toList(json['priceFactorsUr']),
      needsFollowUp: json['needsFollowUp'] == true,
      followUpQuestions: rawFollowUps is List
          ? rawFollowUps
              .whereType<Map<String, dynamic>>()
              .map(PriceFollowUpQuestion.fromJson)
              .toList()
          : const [],
      disclaimerEn: json['disclaimerEn']?.toString() ?? '',
      disclaimerUr: json['disclaimerUr']?.toString() ?? '',
    );
  }
}

class WorkerFilters {
  const WorkerFilters({
    this.category,
    this.area,
    this.fromArea,
    this.query = '',
    this.verifiedOnly = false,
    this.availableNow = false,
    this.maxDistanceKm,
    this.minRating,
    this.maxRate,
    this.sort = 'rating',
  });

  final ServiceCategory? category;
  final String? area;
  final String? fromArea;
  final String query;
  final bool verifiedOnly;
  final bool availableNow;
  final double? maxDistanceKm;
  final double? minRating;
  final int? maxRate;
  final String sort; // rating | rate | distance | price

  bool get hasActiveFilters =>
      category != null ||
      (area != null && area!.isNotEmpty) ||
      query.trim().isNotEmpty ||
      verifiedOnly ||
      availableNow ||
      maxDistanceKm != null ||
      (minRating != null && minRating! > 0) ||
      maxRate != null;

  int get activeSheetFilterCount {
    int count = 0;
    if (area != null && area!.isNotEmpty) count++;
    if (verifiedOnly) count++;
    if (availableNow) count++;
    if (maxDistanceKm != null) count++;
    if (minRating != null && minRating! > 0) count++;
    if (maxRate != null) count++;
    return count;
  }

  WorkerFilters copyWith({
    ServiceCategory? category,
    bool clearCategory = false,
    String? area,
    bool clearArea = false,
    String? fromArea,
    String? query,
    bool? verifiedOnly,
    bool? availableNow,
    double? maxDistanceKm,
    bool clearMaxDistance = false,
    double? minRating,
    bool clearMinRating = false,
    int? maxRate,
    bool clearMaxRate = false,
    String? sort,
  }) {
    return WorkerFilters(
      category: clearCategory ? null : (category ?? this.category),
      area: clearArea ? null : (area ?? this.area),
      fromArea: fromArea ?? this.fromArea,
      query: query ?? this.query,
      verifiedOnly: verifiedOnly ?? this.verifiedOnly,
      availableNow: availableNow ?? this.availableNow,
      maxDistanceKm:
          clearMaxDistance ? null : (maxDistanceKm ?? this.maxDistanceKm),
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      maxRate: clearMaxRate ? null : (maxRate ?? this.maxRate),
      sort: sort ?? this.sort,
    );
  }
}
