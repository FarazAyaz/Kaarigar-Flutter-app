enum VerificationStatusType {
  notSubmitted('not_submitted', 'Not Submitted'),
  pending('pending', 'Pending Review'),
  approved('approved', 'Approved'),
  rejected('rejected', 'Rejected');

  const VerificationStatusType(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static VerificationStatusType fromApi(String? value) {
    if (value == null) return VerificationStatusType.notSubmitted;
    for (final item in VerificationStatusType.values) {
      if (item.apiValue == value.toLowerCase()) return item;
    }
    return VerificationStatusType.notSubmitted;
  }
}

class VerificationRequestModel {
  const VerificationRequestModel({
    required this.id,
    required this.workerId,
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
  final String identityDetails;
  final String? extractedText;
  final String skillDetails;
  final String? documentUrl;
  final VerificationStatusType status;
  final String? adminRemark;
  final DateTime createdAt;

  factory VerificationRequestModel.fromJson(Map<String, dynamic> json) {
    return VerificationRequestModel(
      id: json['id']?.toString() ?? '',
      workerId: json['workerId']?.toString() ?? '',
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

class VerificationStatusResponse {
  const VerificationStatusResponse({
    required this.hasProfile,
    required this.status,
    required this.isVerified,
    this.adminRemark,
    this.latestRequest,
    this.history = const [],
  });

  final bool hasProfile;
  final VerificationStatusType status;
  final bool isVerified;
  final String? adminRemark;
  final VerificationRequestModel? latestRequest;
  final List<VerificationRequestModel> history;

  bool get canSubmitRequest =>
      hasProfile &&
      !isVerified &&
      (status == VerificationStatusType.notSubmitted ||
          status == VerificationStatusType.rejected);

  factory VerificationStatusResponse.fromJson(Map<String, dynamic> json) {
    final latestJson = json['latestRequest'];
    final historyJson = json['history'];

    return VerificationStatusResponse(
      hasProfile: json['hasProfile'] == true,
      status: VerificationStatusType.fromApi(json['status']?.toString()),
      isVerified: json['isVerified'] == true,
      adminRemark: json['adminRemark']?.toString(),
      latestRequest: latestJson is Map<String, dynamic>
          ? VerificationRequestModel.fromJson(latestJson)
          : null,
      history: historyJson is List
          ? historyJson
              .whereType<Map<String, dynamic>>()
              .map(VerificationRequestModel.fromJson)
              .toList()
          : const [],
    );
  }

  static const empty = VerificationStatusResponse(
    hasProfile: false,
    status: VerificationStatusType.notSubmitted,
    isVerified: false,
  );
}
