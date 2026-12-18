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

class CnicExtractedFields {
  const CnicExtractedFields({
    this.fullName,
    this.fatherOrHusbandName,
    this.gender,
    this.cnicNumber,
    this.dateOfBirth,
    this.issueDate,
    this.expiryDate,
    this.address,
    this.ocrEngine,
    this.confidence,
  });

  final String? fullName;
  final String? fatherOrHusbandName;
  final String? gender;
  final String? cnicNumber;
  final String? dateOfBirth;
  final String? issueDate;
  final String? expiryDate;
  final String? address;
  final String? ocrEngine;
  final double? confidence;

  bool get hasAnyField =>
      (fullName?.isNotEmpty ?? false) ||
      (fatherOrHusbandName?.isNotEmpty ?? false) ||
      (cnicNumber?.isNotEmpty ?? false) ||
      (dateOfBirth?.isNotEmpty ?? false) ||
      (issueDate?.isNotEmpty ?? false) ||
      (expiryDate?.isNotEmpty ?? false);

  factory CnicExtractedFields.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic v) {
      final s = v?.toString().trim();
      return (s != null && s.isNotEmpty) ? s : null;
    }

    return CnicExtractedFields(
      fullName: clean(json['fullName']),
      fatherOrHusbandName: clean(json['fatherOrHusbandName']),
      gender: clean(json['gender']),
      cnicNumber: clean(json['cnicNumber']),
      dateOfBirth: clean(json['dateOfBirth']),
      issueDate: clean(json['issueDate']),
      expiryDate: clean(json['expiryDate']),
      address: clean(json['address']),
      ocrEngine: clean(json['ocrEngine']),
      confidence: (json['confidence'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    String? nonEmpty(String? v) {
      final t = v?.trim();
      return (t != null && t.isNotEmpty) ? t : null;
    }

    return {
      'fullName': nonEmpty(fullName),
      'fatherOrHusbandName': nonEmpty(fatherOrHusbandName),
      if (nonEmpty(gender) != null) 'gender': nonEmpty(gender),
      'cnicNumber': nonEmpty(cnicNumber),
      'dateOfBirth': nonEmpty(dateOfBirth),
      'issueDate': nonEmpty(issueDate),
      'expiryDate': nonEmpty(expiryDate),
      if (nonEmpty(address) != null) 'address': nonEmpty(address),
      'ocrEngine': nonEmpty(ocrEngine),
      'confidence': confidence,
    };
  }
}

class VerificationRequestModel {
  const VerificationRequestModel({
    required this.id,
    required this.workerId,
    required this.identityDetails,
    this.extractedText,
    this.extractedFields,
    required this.skillDetails,
    this.documentUrl,
    this.backDocumentUrl,
    required this.status,
    this.adminRemark,
    required this.createdAt,
  });

  final String id;
  final String workerId;
  final String identityDetails;
  final String? extractedText;
  final CnicExtractedFields? extractedFields;
  final String skillDetails;
  final String? documentUrl;
  final String? backDocumentUrl;
  final VerificationStatusType status;
  final String? adminRemark;
  final DateTime createdAt;

  factory VerificationRequestModel.fromJson(Map<String, dynamic> json) {
    return VerificationRequestModel(
      id: json['id']?.toString() ?? '',
      workerId: json['workerId']?.toString() ?? '',
      identityDetails: json['identityDetails']?.toString() ?? '',
      extractedText: json['extractedText']?.toString(),
      extractedFields: json['extractedFields'] is Map<String, dynamic>
          ? CnicExtractedFields.fromJson(
              json['extractedFields'] as Map<String, dynamic>,
            )
          : null,
      skillDetails: json['skillDetails']?.toString() ?? '',
      documentUrl: json['documentUrl']?.toString(),
      backDocumentUrl: json['backDocumentUrl']?.toString(),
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
