import '../../../core/constants/app_constants.dart';

class ReceivedReviewModel {
  const ReceivedReviewModel({
    required this.id,
    required this.rating,
    required this.comment,
    required this.customerName,
    required this.category,
    required this.createdAt,
  });

  final String id;
  final int rating;
  final String comment;
  final String customerName;
  final ServiceCategory? category;
  final DateTime createdAt;

  factory ReceivedReviewModel.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] is Map<String, dynamic>
        ? json['customer'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final booking = json['booking'] is Map<String, dynamic>
        ? json['booking'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return ReceivedReviewModel(
      id: json['id']?.toString() ?? '',
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      customerName: customer['name']?.toString() ?? 'Customer',
      category: ServiceCategory.fromApi(booking['category']?.toString()),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class WorkerReviewsSummaryModel {
  const WorkerReviewsSummaryModel({
    required this.avgRating,
    required this.reviewCount,
    required this.distribution,
    required this.reviews,
  });

  final double avgRating;
  final int reviewCount;
  final Map<int, int> distribution;
  final List<ReceivedReviewModel> reviews;

  static const empty = WorkerReviewsSummaryModel(
    avgRating: 0.0,
    reviewCount: 0,
    distribution: {5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
    reviews: [],
  );

  factory WorkerReviewsSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawDist = json['distribution'];
    final dist = <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    if (rawDist is Map) {
      for (final star in [5, 4, 3, 2, 1]) {
        final v = rawDist['$star'] ?? rawDist[star];
        if (v is num) dist[star] = v.toInt();
      }
    }

    final rawReviews = json['reviews'];
    return WorkerReviewsSummaryModel(
      avgRating: (json['avgRating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      distribution: dist,
      reviews: rawReviews is List
          ? rawReviews
              .whereType<Map<String, dynamic>>()
              .map(ReceivedReviewModel.fromJson)
              .toList()
          : const [],
    );
  }
}
