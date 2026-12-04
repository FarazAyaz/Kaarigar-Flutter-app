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
  final int reviewCount;
  final double ratingAverage;

  factory WorkerProfileModel.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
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
