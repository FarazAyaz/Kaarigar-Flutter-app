import '../../../core/constants/app_constants.dart';

class BookingModel {
  const BookingModel({
    required this.id,
    required this.customerId,
    required this.workerId,
    required this.category,
    required this.description,
    required this.address,
    required this.scheduledDate,
    required this.status,
    this.declineReason,
    required this.createdAt,
    required this.workerName,
    required this.workerPhone,
    required this.workerArea,
    required this.workerRate,
    required this.isWorkerVerified,
    required this.customerName,
    required this.customerPhone,
    this.hasReview = false,
  });

  final String id;
  final String customerId;
  final String workerId;
  final ServiceCategory category;
  final String description;
  final String address;
  final DateTime scheduledDate;
  final BookingStatus status;
  final String? declineReason;
  final DateTime createdAt;

  final String workerName;
  final String workerPhone;
  final String workerArea;
  final int workerRate;
  final bool isWorkerVerified;

  final String customerName;
  final String customerPhone;
  final bool hasReview;

  bool get isActive =>
      status == BookingStatus.pending || status == BookingStatus.accepted;

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    final worker = json['worker'] is Map<String, dynamic>
        ? json['worker'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final workerUser = worker['user'] is Map<String, dynamic>
        ? worker['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final customer = json['customer'] is Map<String, dynamic>
        ? json['customer'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return BookingModel(
      id: json['id']?.toString() ?? '',
      customerId: json['customerId']?.toString() ?? '',
      workerId: json['workerId']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      description: json['description']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      scheduledDate:
          DateTime.tryParse(json['scheduledDate']?.toString() ?? '') ??
              DateTime.now(),
      status: BookingStatus.fromApi(json['status']?.toString()),
      declineReason: json['declineReason']?.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      workerName: workerUser['name']?.toString() ?? 'Kaarigar Worker',
      workerPhone: workerUser['phone']?.toString() ?? '',
      workerArea: worker['area']?.toString() ?? '',
      workerRate: (worker['rate'] as num?)?.toInt() ?? 0,
      isWorkerVerified: worker['isVerified'] == true,
      customerName: customer['name']?.toString() ?? 'Customer',
      customerPhone: customer['phone']?.toString() ?? '',
      hasReview: json['review'] != null,
    );
  }
}
