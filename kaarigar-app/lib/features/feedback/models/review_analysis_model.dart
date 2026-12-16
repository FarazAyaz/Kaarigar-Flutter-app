class SentimentDistributionModel {
  const SentimentDistributionModel({
    required this.positive,
    required this.neutral,
    required this.negative,
  });

  final int positive;
  final int neutral;
  final int negative;

  int get total => positive + neutral + negative;

  factory SentimentDistributionModel.fromJson(Map<String, dynamic> json) {
    return SentimentDistributionModel(
      positive: _asInt(json['positive']),
      neutral: _asInt(json['neutral']),
      negative: _asInt(json['negative']),
    );
  }

  static const empty = SentimentDistributionModel(
    positive: 0,
    neutral: 0,
    negative: 0,
  );
}

class ReviewThemeCountModel {
  const ReviewThemeCountModel({
    required this.key,
    required this.labelEn,
    required this.labelUr,
    required this.count,
  });

  final String key;
  final String labelEn;
  final String labelUr;
  final int count;

  String label({required bool isUrdu}) => isUrdu && labelUr.isNotEmpty ? labelUr : labelEn;

  factory ReviewThemeCountModel.fromJson(Map<String, dynamic> json) {
    return ReviewThemeCountModel(
      key: (json['key'] ?? '').toString(),
      labelEn: (json['labelEn'] ?? '').toString(),
      labelUr: (json['labelUr'] ?? '').toString(),
      count: _asInt(json['count']),
    );
  }
}

class ReviewSuggestionModel {
  const ReviewSuggestionModel({
    required this.themeKey,
    required this.en,
    required this.ur,
  });

  final String themeKey;
  final String en;
  final String ur;

  String text({required bool isUrdu}) => isUrdu && ur.isNotEmpty ? ur : en;

  factory ReviewSuggestionModel.fromJson(Map<String, dynamic> json) {
    return ReviewSuggestionModel(
      themeKey: (json['themeKey'] ?? '').toString(),
      en: (json['en'] ?? '').toString(),
      ur: (json['ur'] ?? '').toString(),
    );
  }
}

class WorkerReviewInsightsModel {
  const WorkerReviewInsightsModel({
    required this.totalReviews,
    required this.averageRating,
    required this.hasSufficientData,
    required this.minimumReviewsRequired,
    this.insufficientDataMessageEn,
    this.insufficientDataMessageUr,
    required this.sentimentDistribution,
    required this.praisedQualities,
    required this.commonComplaints,
    required this.improvementSuggestions,
    required this.summaryEn,
    required this.summaryUr,
    required this.source,
    required this.usedFallback,
    required this.analysisModeNoticeEn,
    required this.analysisModeNoticeUr,
  });

  final int totalReviews;
  final double? averageRating;
  final bool hasSufficientData;
  final int minimumReviewsRequired;
  final String? insufficientDataMessageEn;
  final String? insufficientDataMessageUr;
  final SentimentDistributionModel sentimentDistribution;
  final List<ReviewThemeCountModel> praisedQualities;
  final List<ReviewThemeCountModel> commonComplaints;
  final List<ReviewSuggestionModel> improvementSuggestions;
  final String summaryEn;
  final String summaryUr;
  final String source;
  final bool usedFallback;
  final String analysisModeNoticeEn;
  final String analysisModeNoticeUr;

  String summary({required bool isUrdu}) => isUrdu && summaryUr.isNotEmpty ? summaryUr : summaryEn;

  String? insufficientMessage({required bool isUrdu}) =>
      isUrdu ? (insufficientDataMessageUr ?? insufficientDataMessageEn) : insufficientDataMessageEn;

  String modeNotice({required bool isUrdu}) =>
      isUrdu && analysisModeNoticeUr.isNotEmpty ? analysisModeNoticeUr : analysisModeNoticeEn;

  factory WorkerReviewInsightsModel.fromJson(Map<String, dynamic> json) {
    return WorkerReviewInsightsModel(
      totalReviews: _asInt(json['totalReviews']),
      averageRating: _asNullableDouble(json['averageRating']),
      hasSufficientData: json['hasSufficientData'] == true,
      minimumReviewsRequired: _asInt(json['minimumReviewsRequired'], defaultValue: 3),
      insufficientDataMessageEn: json['insufficientDataMessageEn']?.toString(),
      insufficientDataMessageUr: json['insufficientDataMessageUr']?.toString(),
      sentimentDistribution: json['sentimentDistribution'] is Map<String, dynamic>
          ? SentimentDistributionModel.fromJson(
              json['sentimentDistribution'] as Map<String, dynamic>,
            )
          : SentimentDistributionModel.empty,
      praisedQualities: _parseThemes(json['praisedQualities']),
      commonComplaints: _parseThemes(json['commonComplaints']),
      improvementSuggestions: _parseSuggestions(json['improvementSuggestions']),
      summaryEn: (json['summaryEn'] ?? '').toString(),
      summaryUr: (json['summaryUr'] ?? '').toString(),
      source: (json['source'] ?? 'fallback').toString(),
      usedFallback: json['usedFallback'] != false,
      analysisModeNoticeEn: (json['analysisModeNoticeEn'] ?? '').toString(),
      analysisModeNoticeUr: (json['analysisModeNoticeUr'] ?? '').toString(),
    );
  }
}

class CategoryFeedbackInsightModel {
  const CategoryFeedbackInsightModel({
    required this.category,
    required this.labelEn,
    required this.labelUr,
    required this.totalReviews,
    required this.averageRating,
    required this.hasSufficientData,
    required this.sentimentDistribution,
    this.topPositiveTheme,
    this.topNegativeTheme,
    this.insufficientDataMessageEn,
    this.insufficientDataMessageUr,
  });

  final String category;
  final String labelEn;
  final String labelUr;
  final int totalReviews;
  final double? averageRating;
  final bool hasSufficientData;
  final SentimentDistributionModel sentimentDistribution;
  final ReviewThemeCountModel? topPositiveTheme;
  final ReviewThemeCountModel? topNegativeTheme;
  final String? insufficientDataMessageEn;
  final String? insufficientDataMessageUr;

  String label({required bool isUrdu}) => isUrdu && labelUr.isNotEmpty ? labelUr : labelEn;

  factory CategoryFeedbackInsightModel.fromJson(Map<String, dynamic> json) {
    return CategoryFeedbackInsightModel(
      category: (json['category'] ?? '').toString(),
      labelEn: (json['labelEn'] ?? '').toString(),
      labelUr: (json['labelUr'] ?? '').toString(),
      totalReviews: _asInt(json['totalReviews']),
      averageRating: _asNullableDouble(json['averageRating']),
      hasSufficientData: json['hasSufficientData'] == true,
      sentimentDistribution: json['sentimentDistribution'] is Map<String, dynamic>
          ? SentimentDistributionModel.fromJson(
              json['sentimentDistribution'] as Map<String, dynamic>,
            )
          : SentimentDistributionModel.empty,
      topPositiveTheme: json['topPositiveTheme'] is Map<String, dynamic>
          ? ReviewThemeCountModel.fromJson(json['topPositiveTheme'] as Map<String, dynamic>)
          : null,
      topNegativeTheme: json['topNegativeTheme'] is Map<String, dynamic>
          ? ReviewThemeCountModel.fromJson(json['topNegativeTheme'] as Map<String, dynamic>)
          : null,
      insufficientDataMessageEn: json['insufficientDataMessageEn']?.toString(),
      insufficientDataMessageUr: json['insufficientDataMessageUr']?.toString(),
    );
  }
}

class AdminReviewInsightsModel {
  const AdminReviewInsightsModel({
    required this.totalReviews,
    required this.averageRating,
    required this.hasSufficientData,
    required this.minimumReviewsRequired,
    this.insufficientDataMessageEn,
    this.insufficientDataMessageUr,
    required this.sentimentDistribution,
    required this.commonPositiveThemes,
    required this.commonNegativeThemes,
    required this.frequentlyReportedIssues,
    required this.categoryInsights,
    required this.summaryEn,
    required this.summaryUr,
    required this.source,
    required this.usedFallback,
    required this.analysisModeNoticeEn,
    required this.analysisModeNoticeUr,
  });

  final int totalReviews;
  final double? averageRating;
  final bool hasSufficientData;
  final int minimumReviewsRequired;
  final String? insufficientDataMessageEn;
  final String? insufficientDataMessageUr;
  final SentimentDistributionModel sentimentDistribution;
  final List<ReviewThemeCountModel> commonPositiveThemes;
  final List<ReviewThemeCountModel> commonNegativeThemes;
  final List<ReviewThemeCountModel> frequentlyReportedIssues;
  final List<CategoryFeedbackInsightModel> categoryInsights;
  final String summaryEn;
  final String summaryUr;
  final String source;
  final bool usedFallback;
  final String analysisModeNoticeEn;
  final String analysisModeNoticeUr;

  String summary({required bool isUrdu}) => isUrdu && summaryUr.isNotEmpty ? summaryUr : summaryEn;

  String? insufficientMessage({required bool isUrdu}) =>
      isUrdu ? (insufficientDataMessageUr ?? insufficientDataMessageEn) : insufficientDataMessageEn;

  String modeNotice({required bool isUrdu}) =>
      isUrdu && analysisModeNoticeUr.isNotEmpty ? analysisModeNoticeUr : analysisModeNoticeEn;

  factory AdminReviewInsightsModel.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['categoryInsights'] as List<dynamic>? ?? const [];
    return AdminReviewInsightsModel(
      totalReviews: _asInt(json['totalReviews']),
      averageRating: _asNullableDouble(json['averageRating']),
      hasSufficientData: json['hasSufficientData'] == true,
      minimumReviewsRequired: _asInt(json['minimumReviewsRequired'], defaultValue: 3),
      insufficientDataMessageEn: json['insufficientDataMessageEn']?.toString(),
      insufficientDataMessageUr: json['insufficientDataMessageUr']?.toString(),
      sentimentDistribution: json['sentimentDistribution'] is Map<String, dynamic>
          ? SentimentDistributionModel.fromJson(
              json['sentimentDistribution'] as Map<String, dynamic>,
            )
          : SentimentDistributionModel.empty,
      commonPositiveThemes: _parseThemes(json['commonPositiveThemes']),
      commonNegativeThemes: _parseThemes(json['commonNegativeThemes']),
      frequentlyReportedIssues: _parseThemes(json['frequentlyReportedIssues']),
      categoryInsights: rawCategories
          .whereType<Map<String, dynamic>>()
          .map(CategoryFeedbackInsightModel.fromJson)
          .toList(),
      summaryEn: (json['summaryEn'] ?? '').toString(),
      summaryUr: (json['summaryUr'] ?? '').toString(),
      source: (json['source'] ?? 'fallback').toString(),
      usedFallback: json['usedFallback'] != false,
      analysisModeNoticeEn: (json['analysisModeNoticeEn'] ?? '').toString(),
      analysisModeNoticeUr: (json['analysisModeNoticeUr'] ?? '').toString(),
    );
  }
}

List<ReviewThemeCountModel> _parseThemes(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().map(ReviewThemeCountModel.fromJson).toList();
}

List<ReviewSuggestionModel> _parseSuggestions(dynamic raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map<String, dynamic>>().map(ReviewSuggestionModel.fromJson).toList();
}

int _asInt(dynamic value, {int defaultValue = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}') ?? defaultValue;
}

double? _asNullableDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
}
