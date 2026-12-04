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

  factory PublicWorkerModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawSkills = json['skills'];

    return PublicWorkerModel(
      id: json['id']?.toString() ?? '',
      userId: json['userId']?.toString() ?? user['id']?.toString() ?? '',
      name: user['name']?.toString() ?? 'Kaarigar Pro',
      phone: user['phone']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      area: json['area']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      isVerified: json['isVerified'] == true,
      avgRating: (json['avgRating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      completedJobs: (json['completedJobs'] as num?)?.toInt() ?? 0,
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
  });

  final String id;
  final int rating;
  final String comment;
  final String customerName;
  final DateTime createdAt;

  factory WorkerReviewModel.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] is Map<String, dynamic>
        ? json['customer'] as Map<String, dynamic>
        : const <String, dynamic>{};
    return WorkerReviewModel(
      id: json['id']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      customerName: customer['name']?.toString() ?? 'Customer',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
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
    this.query = '',
    this.verifiedOnly = false,
    this.minRating,
    this.maxRate,
    this.sort = 'rating',
  });

  final ServiceCategory? category;
  final String? area;
  final String query;
  final bool verifiedOnly;
  final double? minRating;
  final int? maxRate;
  final String sort; // rating | rate

  bool get hasActiveFilters =>
      category != null ||
      (area != null && area!.isNotEmpty) ||
      query.trim().isNotEmpty ||
      verifiedOnly ||
      (minRating != null && minRating! > 0) ||
      maxRate != null;

  int get activeSheetFilterCount {
    int count = 0;
    if (area != null && area!.isNotEmpty) count++;
    if (verifiedOnly) count++;
    if (minRating != null && minRating! > 0) count++;
    if (maxRate != null) count++;
    return count;
  }

  WorkerFilters copyWith({
    ServiceCategory? category,
    bool clearCategory = false,
    String? area,
    bool clearArea = false,
    String? query,
    bool? verifiedOnly,
    double? minRating,
    bool clearMinRating = false,
    int? maxRate,
    bool clearMaxRate = false,
    String? sort,
  }) {
    return WorkerFilters(
      category: clearCategory ? null : (category ?? this.category),
      area: clearArea ? null : (area ?? this.area),
      query: query ?? this.query,
      verifiedOnly: verifiedOnly ?? this.verifiedOnly,
      minRating: clearMinRating ? null : (minRating ?? this.minRating),
      maxRate: clearMaxRate ? null : (maxRate ?? this.maxRate),
      sort: sort ?? this.sort,
    );
  }
}
