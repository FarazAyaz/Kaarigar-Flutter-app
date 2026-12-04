class AdminActivityItem {
  const AdminActivityItem({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.referenceId,
    required this.createdAt,
  });

  final String id;
  final String type; // verification | booking | complaint
  final String title;
  final String subtitle;
  final String status;
  final String referenceId;
  final DateTime createdAt;

  factory AdminActivityItem.fromJson(Map<String, dynamic> json) {
    return AdminActivityItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'verification',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      referenceId: json['referenceId']?.toString() ?? '',
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class AdminStatsModel {
  const AdminStatsModel({
    required this.totalUsers,
    required this.totalCustomers,
    required this.totalWorkers,
    required this.verifiedWorkers,
    required this.pendingVerifications,
    required this.totalBookings,
    required this.openComplaints,
    required this.recentActivity,
    this.bookingsByCategory = const {},
  });

  final int totalUsers;
  final int totalCustomers;
  final int totalWorkers;
  final int verifiedWorkers;
  final int pendingVerifications;
  final int totalBookings;
  final int openComplaints;
  final List<AdminActivityItem> recentActivity;
  final Map<String, int> bookingsByCategory;

  factory AdminStatsModel.fromJson(Map<String, dynamic> json) {
    final rawActivity = json['recentActivity'];
    final rawByCat = json['bookingsByCategory'];
    final byCat = <String, int>{};
    if (rawByCat is Map) {
      rawByCat.forEach((k, v) {
        byCat[k.toString()] = (v as num?)?.toInt() ?? 0;
      });
    }
    return AdminStatsModel(
      totalUsers: (json['totalUsers'] as num?)?.toInt() ?? 0,
      totalCustomers: (json['totalCustomers'] as num?)?.toInt() ?? 0,
      totalWorkers: (json['totalWorkers'] as num?)?.toInt() ?? 0,
      verifiedWorkers: (json['verifiedWorkers'] as num?)?.toInt() ?? 0,
      pendingVerifications:
          (json['pendingVerifications'] as num?)?.toInt() ?? 0,
      totalBookings: (json['totalBookings'] as num?)?.toInt() ?? 0,
      openComplaints: (json['openComplaints'] as num?)?.toInt() ?? 0,
      bookingsByCategory: byCat,
      recentActivity: rawActivity is List
          ? rawActivity
              .whereType<Map<String, dynamic>>()
              .map(AdminActivityItem.fromJson)
              .toList()
          : const [],
    );
  }
}
