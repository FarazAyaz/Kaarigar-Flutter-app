import '../../../core/constants/app_constants.dart';
import '../../worker/models/verification_model.dart';

class AdminVerificationItem {
  const AdminVerificationItem({
    required this.id,
    required this.workerId,
    required this.workerName,
    required this.workerEmail,
    required this.workerPhone,
    required this.category,
    required this.skills,
    required this.rate,
    required this.area,
    required this.bio,
    required this.isWorkerVerified,
    required this.identityDetails,
    this.extractedText,
    required this.skillDetails,
    this.documentUrl,
    required this.status,
    this.adminRemark,
    required this.createdAt,
  });

  final String id;
  final String workerId;
  final String workerName;
  final String workerEmail;
  final String workerPhone;
  final ServiceCategory category;
  final List<String> skills;
  final int rate;
  final String area;
  final String bio;
  final bool isWorkerVerified;
  final String identityDetails;
  final String? extractedText;
  final String skillDetails;
  final String? documentUrl;
  final VerificationStatusType status;
  final String? adminRemark;
  final DateTime createdAt;

  bool get isPending => status == VerificationStatusType.pending;
  bool get hasExtractedText =>
      extractedText != null && extractedText!.trim().isNotEmpty;

  factory AdminVerificationItem.fromJson(Map<String, dynamic> json) {
    final worker = json['worker'] is Map<String, dynamic>
        ? json['worker'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final user = worker['user'] is Map<String, dynamic>
        ? worker['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawSkills = worker['skills'];

    return AdminVerificationItem(
      id: json['id']?.toString() ?? '',
      workerId: json['workerId']?.toString() ?? worker['id']?.toString() ?? '',
      workerName: user['name']?.toString() ?? 'Unknown Worker',
      workerEmail: user['email']?.toString() ?? '',
      workerPhone: user['phone']?.toString() ?? '',
      category: ServiceCategory.fromApi(worker['category']?.toString()) ??
          ServiceCategory.electrician,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      rate: (worker['rate'] as num?)?.toInt() ?? 0,
      area: worker['area']?.toString() ?? '',
      bio: worker['bio']?.toString() ?? '',
      isWorkerVerified: worker['isVerified'] == true,
      identityDetails: json['identityDetails']?.toString() ?? '',
      extractedText: json['extractedText']?.toString(),
      skillDetails: json['skillDetails']?.toString() ?? '',
      documentUrl: json['documentUrl']?.toString(),
      status: VerificationStatusType.fromApi(json['status']?.toString()),
      adminRemark: json['adminRemark']?.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
