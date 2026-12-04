import '../../../core/constants/app_constants.dart';

enum ComplaintStatusType {
  open('open', 'Open'),
  inReview('in_review', 'In Review'),
  resolved('resolved', 'Resolved'),
  dismissed('dismissed', 'Dismissed');

  const ComplaintStatusType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  bool get isActionable =>
      this == ComplaintStatusType.open || this == ComplaintStatusType.inReview;

  static ComplaintStatusType fromApi(String? value) {
    if (value == null) return ComplaintStatusType.open;
    for (final item in ComplaintStatusType.values) {
      if (item.apiValue == value.toLowerCase()) return item;
    }
    return ComplaintStatusType.open;
  }
}

class ComplaintModel {
  const ComplaintModel({
    required this.id,
    required this.customerId,
    required this.workerId,
    required this.description,
    required this.status,
    this.adminRemark,
    required this.createdAt,
    required this.customerName,
    required this.customerPhone,
    required this.workerName,
    required this.workerCategory,
    required this.workerArea,
  });

  final String id;
  final String customerId;
  final String workerId;
  final String description;
  final ComplaintStatusType status;
  final String? adminRemark;
  final DateTime createdAt;

  final String customerName;
  final String customerPhone;
  final String workerName;
  final ServiceCategory workerCategory;
  final String workerArea;

  factory ComplaintModel.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] is Map<String, dynamic>
        ? json['customer'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final worker = json['worker'] is Map<String, dynamic>
        ? json['worker'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final workerUser = worker['user'] is Map<String, dynamic>
        ? worker['user'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return ComplaintModel(
      id: json['id']?.toString() ?? '',
      customerId: json['customerId']?.toString() ?? '',
      workerId: json['workerId']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      status: ComplaintStatusType.fromApi(json['status']?.toString()),
      adminRemark: json['adminRemark']?.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      customerName: customer['name']?.toString() ?? 'Customer',
      customerPhone: customer['phone']?.toString() ?? '',
      workerName: workerUser['name']?.toString() ?? 'Worker',
      workerCategory: ServiceCategory.fromApi(worker['category']?.toString()) ??
          ServiceCategory.electrician,
      workerArea: worker['area']?.toString() ?? '',
    );
  }
}
