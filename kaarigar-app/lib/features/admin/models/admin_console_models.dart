class WeeklyTradePoint {
  const WeeklyTradePoint({
    required this.label,
    required this.electrician,
    required this.plumber,
    required this.ac,
    required this.other,
  });

  final String label;
  final int electrician;
  final int plumber;
  final int ac;
  final int other;

  int get total => electrician + plumber + ac + other;

  factory WeeklyTradePoint.fromJson(Map<String, dynamic> json) {
    return WeeklyTradePoint(
      label: json['label']?.toString() ?? '',
      electrician: (json['electrician'] as num?)?.toInt() ?? 0,
      plumber: (json['plumber'] as num?)?.toInt() ?? 0,
      ac: (json['ac'] as num?)?.toInt() ?? 0,
      other: (json['other'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdminOverviewModel {
  const AdminOverviewModel({
    required this.workersOnline,
    required this.freeWorkers,
    required this.busyWorkers,
    required this.offlineWorkers,
    required this.totalWorkers,
    required this.bookingsToday,
    required this.avgRating,
    required this.totalReviews,
    required this.pendingVerifications,
    required this.openFlagsCount,
    required this.openComplaints,
    required this.doubleBookingCount,
    required this.weeklyByTrade,
    required this.aiAlerts,
  });

  final int workersOnline;
  final int freeWorkers;
  final int busyWorkers;
  final int offlineWorkers;
  final int totalWorkers;
  final int bookingsToday;
  final double avgRating;
  final int totalReviews;
  final int pendingVerifications;
  final int openFlagsCount;
  final int openComplaints;
  final int doubleBookingCount;
  final List<WeeklyTradePoint> weeklyByTrade;
  final List<AdminFlagItem> aiAlerts;

  factory AdminOverviewModel.fromJson(Map<String, dynamic> json) {
    final rawWeekly = (json['weeklyByTrade'] as List<dynamic>?) ?? const [];
    final rawAlerts = (json['aiAlerts'] as List<dynamic>?) ?? const [];
    return AdminOverviewModel(
      workersOnline: (json['workersOnline'] as num?)?.toInt() ?? 0,
      freeWorkers: (json['freeWorkers'] as num?)?.toInt() ?? 0,
      busyWorkers: (json['busyWorkers'] as num?)?.toInt() ?? 0,
      offlineWorkers: (json['offlineWorkers'] as num?)?.toInt() ?? 0,
      totalWorkers: (json['totalWorkers'] as num?)?.toInt() ?? 0,
      bookingsToday: (json['bookingsToday'] as num?)?.toInt() ?? 0,
      avgRating: (json['avgRating'] as num?)?.toDouble() ?? 0,
      totalReviews: (json['totalReviews'] as num?)?.toInt() ?? 0,
      pendingVerifications: (json['pendingVerifications'] as num?)?.toInt() ?? 0,
      openFlagsCount: (json['openFlagsCount'] as num?)?.toInt() ?? 0,
      openComplaints: (json['openComplaints'] as num?)?.toInt() ?? 0,
      doubleBookingCount: (json['doubleBookingCount'] as num?)?.toInt() ?? 0,
      weeklyByTrade: rawWeekly
          .whereType<Map<String, dynamic>>()
          .map(WeeklyTradePoint.fromJson)
          .toList(),
      aiAlerts: rawAlerts
          .whereType<Map<String, dynamic>>()
          .map(AdminFlagItem.fromJson)
          .toList(),
    );
  }
}

class AdminWorkerRow {
  const AdminWorkerRow({
    required this.id,
    required this.name,
    required this.phone,
    required this.category,
    required this.area,
    required this.rate,
    required this.isVerified,
    required this.isAvailable,
    required this.isSuspended,
    required this.liveStatus,
    required this.trustScore,
    required this.jobsCompleted,
    required this.avgRating,
    this.latestVerificationId,
  });

  final String id;
  final String name;
  final String phone;
  final String category;
  final String area;
  final int rate;
  final bool isVerified;
  final bool isAvailable;
  final bool isSuspended;
  final String liveStatus;
  final int trustScore;
  final int jobsCompleted;
  final double avgRating;
  final String? latestVerificationId;

  factory AdminWorkerRow.fromJson(Map<String, dynamic> json) {
    return AdminWorkerRow(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Worker',
      phone: json['phone']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      area: json['area']?.toString() ?? '',
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      isVerified: json['isVerified'] == true,
      isAvailable: json['isAvailable'] == true,
      isSuspended: json['isSuspended'] == true,
      liveStatus: json['liveStatus']?.toString() ?? 'offline',
      trustScore: (json['trustScore'] as num?)?.toInt() ?? 80,
      jobsCompleted: (json['jobsCompleted'] as num?)?.toInt() ?? 0,
      avgRating: (json['avgRating'] as num?)?.toDouble() ?? 0,
      latestVerificationId: json['latestVerificationId'] as String?,
    );
  }
}

class AdminBookingRow {
  const AdminBookingRow({
    required this.id,
    required this.category,
    required this.description,
    required this.status,
    required this.agreedPrice,
    required this.customerName,
    required this.workerName,
    required this.workerLiveStatus,
    this.startedAt,
    required this.createdAt,
  });

  final String id;
  final String category;
  final String description;
  final String status;
  final int agreedPrice;
  final String customerName;
  final String workerName;
  final String workerLiveStatus;
  final DateTime? startedAt;
  final DateTime createdAt;

  factory AdminBookingRow.fromJson(Map<String, dynamic> json) {
    return AdminBookingRow(
      id: json['id']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'pending',
      agreedPrice: (json['agreedPrice'] as num?)?.toInt() ?? 0,
      customerName: json['customerName']?.toString() ?? '',
      workerName: json['workerName']?.toString() ?? '',
      workerLiveStatus: json['workerLiveStatus']?.toString() ?? 'offline',
      startedAt: json['startedAt'] != null
          ? DateTime.tryParse(json['startedAt'].toString())
          : null,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
              DateTime.now(),
    );
  }
}

class AdminFlagItem {
  const AdminFlagItem({
    required this.id,
    required this.type,
    required this.severity,
    required this.reason,
    required this.status,
    this.reviewComment,
    this.customerName,
    this.workerName,
    required this.createdAt,
  });

  final String id;
  final String type;
  final String severity;
  final String reason;
  final String status;
  final String? reviewComment;
  final String? customerName;
  final String? workerName;
  final DateTime createdAt;

  String get titleLabel => switch (type) {
        'fake_review' => 'Possible fake review',
        'abusive_voice' => 'Abusive language detected',
        'price_too_high' => 'Price far above fair range',
        _ => 'Flagged item',
      };

  factory AdminFlagItem.fromJson(Map<String, dynamic> json) {
    return AdminFlagItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'other',
      severity: json['severity']?.toString() ?? 'medium',
      reason: json['reason']?.toString() ?? '',
      status: json['status']?.toString() ?? 'open',
      reviewComment: json['reviewComment'] as String?,
      customerName: json['customerName'] as String?,
      workerName: json['workerName'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
              DateTime.now(),
    );
  }
}

class AdminTrustSummary {
  const AdminTrustSummary({
    required this.high90Plus,
    required this.good70To89,
    required this.watchUnder70,
    required this.reviewsThisWeek,
    required this.autoApproved,
    required this.flaggedForAdmin,
  });

  final int high90Plus;
  final int good70To89;
  final int watchUnder70;
  final int reviewsThisWeek;
  final int autoApproved;
  final int flaggedForAdmin;

  factory AdminTrustSummary.fromJson(Map<String, dynamic> json) {
    final dist = (json['distribution'] as Map<String, dynamic>?) ?? const {};
    return AdminTrustSummary(
      high90Plus: (dist['high90Plus'] as num?)?.toInt() ?? 0,
      good70To89: (dist['good70To89'] as num?)?.toInt() ?? 0,
      watchUnder70: (dist['watchUnder70'] as num?)?.toInt() ?? 0,
      reviewsThisWeek: (json['reviewsThisWeek'] as num?)?.toInt() ?? 0,
      autoApproved: (json['autoApproved'] as num?)?.toInt() ?? 0,
      flaggedForAdmin: (json['flaggedForAdmin'] as num?)?.toInt() ?? 0,
    );
  }
}
