import '../../../core/constants/app_constants.dart';
import '../../auth/models/user_model.dart';

class WorkerProfileModel {
  const WorkerProfileModel({
    required this.id,
    required this.userId,
    required this.category,
    required this.skills,
    required this.rate,
    required this.area,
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
  });

  final String id;
  final String userId;
  final ServiceCategory category;
  final List<String> skills;
  final int rate;
  final String area;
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

  WorkerProfileModel copyWith({
    bool? isAvailable,
    String? profilePhotoUrl,
    List<String>? workPhotoUrls,
  }) {
    return WorkerProfileModel(
      id: id,
      userId: userId,
      category: category,
      skills: skills,
      rate: rate,
      area: area,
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
    );
  }

  factory WorkerProfileModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    final rawWorkPhotos = json['workPhotoUrls'];
    return WorkerProfileModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      area: json['area']?.toString() ?? '',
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
    );
  }

  Map<String, dynamic> toPayload() {
    return {
      'category': category.apiValue,
      'skills': skills,
      'rate': rate,
      'area': area,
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

class ExtractedVoiceProfile {
  const ExtractedVoiceProfile({
    this.name,
    required this.category,
    required this.experienceYears,
    required this.area,
    required this.rate,
    required this.skills,
    required this.bioEn,
    required this.bioUr,
    required this.source,
  });

  final String? name;
  final ServiceCategory category;
  final int experienceYears;
  final String area;
  final int rate;
  final List<String> skills;
  final String bioEn;
  final String bioUr;
  final String source;

  factory ExtractedVoiceProfile.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    return ExtractedVoiceProfile(
      name: json['name'] as String?,
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 3,
      area: json['area']?.toString() ?? 'G-10',
      rate: (json['rate'] as num?)?.toInt() ?? 1000,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const ['General Repair'],
      bioEn: json['bioEn']?.toString() ?? '',
      bioUr: json['bioUr']?.toString() ?? '',
      source: json['source']?.toString() ?? 'fallback',
    );
  }
}
