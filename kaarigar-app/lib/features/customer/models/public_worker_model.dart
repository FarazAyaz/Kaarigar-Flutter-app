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

  factory AiDiagnosisModel.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['photoUrls'];
    return AiDiagnosisModel(
      issueTitle: json['issueTitle']?.toString() ?? 'Home repair issue',
      explanation: json['explanation']?.toString() ?? '',
      urduBrief: json['urduBrief']?.toString() ?? '',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.75,
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      urgencySuggestion:
          BookingUrgency.fromApi(json['urgencySuggestion']?.toString()),
      priceMin: (json['priceMin'] as num?)?.toInt() ?? 800,
      priceMax: (json['priceMax'] as num?)?.toInt() ?? 1500,
      source: json['source']?.toString() ?? 'fallback',
      transcript: json['transcript'] as String?,
      photoUrls: rawPhotos is List
          ? rawPhotos.map((e) => e.toString()).toList()
          : const [],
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
