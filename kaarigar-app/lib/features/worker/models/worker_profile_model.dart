import '../../../core/constants/app_constants.dart';
import '../../auth/models/user_model.dart';

class WorkerProfileModel {
  const WorkerProfileModel({
    required this.id,
    required this.userId,
    required this.category,
    required this.skills,
    required this.rate,
    this.city = 'Islamabad',
    required this.area,
    this.workingHours = '',
    required this.bio,
    required this.isVerified,
    this.isAvailable = false,
    this.isSuspended = false,
    this.experienceYears = 0,
    this.jobsCompleted = 0,
    this.onTimePercent,
    this.trustScore = 80,
    this.profilePhotoUrl,
    this.workPhotoUrls = const [],
    this.aiReviewSummary,
    this.reviewCount = 0,
    this.ratingAverage = 0.0,
    this.userName,
    this.userPhone,
  });

  final String id;
  final String userId;
  final ServiceCategory category;
  final List<String> skills;
  final int rate;
  final String city;
  final String area;
  final String workingHours;
  final String bio;
  final bool isVerified;
  final bool isAvailable;
  final bool isSuspended;
  final int experienceYears;
  final int jobsCompleted;
  final int? onTimePercent;
  final int trustScore;
  final String? profilePhotoUrl;
  final List<String> workPhotoUrls;
  final String? aiReviewSummary;
  final int reviewCount;
  final double ratingAverage;
  final String? userName;
  final String? userPhone;

  WorkerProfileModel copyWith({
    bool? isAvailable,
    String? profilePhotoUrl,
    List<String>? workPhotoUrls,
    String? city,
    String? workingHours,
    String? userName,
    String? userPhone,
  }) {
    return WorkerProfileModel(
      id: id,
      userId: userId,
      category: category,
      skills: skills,
      rate: rate,
      city: city ?? this.city,
      area: area,
      workingHours: workingHours ?? this.workingHours,
      bio: bio,
      isVerified: isVerified,
      isAvailable: isAvailable ?? this.isAvailable,
      isSuspended: isSuspended,
      experienceYears: experienceYears,
      jobsCompleted: jobsCompleted,
      onTimePercent: onTimePercent,
      trustScore: trustScore,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      workPhotoUrls: workPhotoUrls ?? this.workPhotoUrls,
      aiReviewSummary: aiReviewSummary,
      reviewCount: reviewCount,
      ratingAverage: ratingAverage,
      userName: userName ?? this.userName,
      userPhone: userPhone ?? this.userPhone,
    );
  }

  factory WorkerProfileModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    final rawWorkPhotos = json['workPhotoUrls'];
    final rawUser = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : null;
    return WorkerProfileModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      city: (json['city']?.toString().trim().isNotEmpty ?? false)
          ? json['city'].toString().trim()
          : 'Islamabad',
      area: json['area']?.toString() ?? '',
      workingHours: json['workingHours']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      isVerified: json['isVerified'] == true,
      isAvailable: json['isAvailable'] == true,
      isSuspended: json['isSuspended'] == true,
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 0,
      jobsCompleted: (json['jobsCompleted'] as num?)?.toInt() ?? 0,
      onTimePercent: (json['onTimePercent'] as num?)?.toInt(),
      trustScore: (json['trustScore'] as num?)?.toInt() ?? 80,
      profilePhotoUrl: json['profilePhotoUrl'] as String?,
      workPhotoUrls: rawWorkPhotos is List
          ? rawWorkPhotos.map((e) => e.toString()).toList()
          : const [],
      aiReviewSummary: json['aiReviewSummary'] as String?,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      ratingAverage: (json['ratingAverage'] as num?)?.toDouble() ?? 0.0,
      userName: rawUser?['name']?.toString(),
      userPhone: rawUser?['phone']?.toString(),
    );
  }

  Map<String, dynamic> toPayload() {
    return {
      'category': category.apiValue,
      'skills': skills,
      'rate': rate,
      'city': city,
      'area': area,
      'workingHours': workingHours,
      'bio': bio,
      'experienceYears': experienceYears,
    };
  }

  WorkerProfileSummary toSummary() {
    return WorkerProfileSummary(
      id: id,
      category: category,
      skills: skills,
      rate: rate,
      area: area,
      bio: bio,
      isVerified: isVerified,
    );
  }
}

class VoiceProfileFollowUp {
  const VoiceProfileFollowUp({
    required this.field,
    required this.questionEn,
    required this.questionUr,
  });

  final String field;
  final String questionEn;
  final String questionUr;

  String text(bool isUrdu) => isUrdu ? questionUr : questionEn;

  factory VoiceProfileFollowUp.fromJson(Map<String, dynamic> json) {
    return VoiceProfileFollowUp(
      field: json['field']?.toString() ?? '',
      questionEn: json['questionEn']?.toString() ?? '',
      questionUr: json['questionUr']?.toString() ?? '',
    );
  }
}

class ExtractedVoiceProfile {
  const ExtractedVoiceProfile({
    this.fullName,
    this.phone,
    this.category,
    this.experienceYears,
    this.city,
    this.area,
    this.workingHours,
    required this.rate,
    this.rateExtracted = false,
    required this.skills,
    this.suggestedSkills = const [],
    required this.bioEn,
    required this.bioUr,
    this.transcript = '',
    this.missingFields = const [],
    this.followUpQuestions = const [],
    this.followUpQuestionEn,
    this.followUpQuestionUr,
    this.isComplete = false,
    required this.source,
    this.usedFallback = true,
    this.fallbackNoticeEn,
    this.fallbackNoticeUr,
    this.audioTranscribed = true,
  });

  final String? fullName;
  final String? phone;
  final ServiceCategory? category;
  final int? experienceYears;
  final String? city;
  final String? area;
  final String? workingHours;
  final int rate;
  final bool rateExtracted;
  final List<String> skills;
  final List<String> suggestedSkills;
  final String bioEn;
  final String bioUr;
  final String transcript;
  final List<String> missingFields;
  final List<VoiceProfileFollowUp> followUpQuestions;
  final String? followUpQuestionEn;
  final String? followUpQuestionUr;
  final bool isComplete;
  final String source;
  final bool usedFallback;
  final String? fallbackNoticeEn;
  final String? fallbackNoticeUr;
  final bool audioTranscribed;

  String? get name => fullName;

  String? nextFollowUp(bool isUrdu) =>
      isUrdu ? (followUpQuestionUr ?? followUpQuestionEn) : followUpQuestionEn;

  String? fallbackNotice(bool isUrdu) =>
      isUrdu ? (fallbackNoticeUr ?? fallbackNoticeEn) : fallbackNoticeEn;

  factory ExtractedVoiceProfile.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    final rawSuggested = json['suggestedSkills'];
    final rawMissing = json['missingFields'];
    final rawFollowUps = json['followUpQuestions'];

    String? cleanStr(dynamic v) {
      final s = v?.toString().trim();
      return (s != null && s.isNotEmpty) ? s : null;
    }

    return ExtractedVoiceProfile(
      fullName: cleanStr(json['fullName']) ?? cleanStr(json['name']),
      phone: cleanStr(json['phone']),
      category: ServiceCategory.fromApi(json['category']?.toString()),
      experienceYears: (json['experienceYears'] as num?)?.toInt(),
      city: cleanStr(json['city']),
      area: cleanStr(json['area']),
      workingHours: cleanStr(json['workingHours']),
      rate: (json['rate'] as num?)?.toInt() ?? 1000,
      rateExtracted: json['rateExtracted'] == true,
      skills: rawSkills is List
          ? rawSkills
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      suggestedSkills: rawSuggested is List
          ? rawSuggested
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      bioEn: json['bioEn']?.toString() ?? '',
      bioUr: json['bioUr']?.toString() ?? '',
      transcript: json['transcript']?.toString() ?? '',
      missingFields: rawMissing is List
          ? rawMissing.map((e) => e.toString()).toList()
          : const [],
      followUpQuestions: rawFollowUps is List
          ? rawFollowUps
              .whereType<Map<String, dynamic>>()
              .map(VoiceProfileFollowUp.fromJson)
              .toList()
          : const [],
      followUpQuestionEn: cleanStr(json['followUpQuestionEn']),
      followUpQuestionUr: cleanStr(json['followUpQuestionUr']),
      isComplete: json['isComplete'] == true,
      source: json['source']?.toString() ?? 'fallback',
      usedFallback: json['usedFallback'] ?? (json['source'] != 'ai'),
      fallbackNoticeEn: cleanStr(json['fallbackNoticeEn']),
      fallbackNoticeUr: cleanStr(json['fallbackNoticeUr']),
      audioTranscribed: json['audioTranscribed'] != false,
    );
  }
}
