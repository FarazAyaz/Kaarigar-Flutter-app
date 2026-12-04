import '../../../core/constants/app_constants.dart';

class WorkerProfileSummary {
  const WorkerProfileSummary({
    required this.id,
    required this.category,
    required this.skills,
    required this.rate,
    required this.area,
    required this.bio,
    required this.isVerified,
  });

  final String id;
  final ServiceCategory category;
  final List<String> skills;
  final int rate;
  final String area;
  final String bio;
  final bool isVerified;

  factory WorkerProfileSummary.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills'];
    return WorkerProfileSummary(
      id: json['id']?.toString() ?? '',
      category: ServiceCategory.fromApi(json['category']?.toString()) ??
          ServiceCategory.electrician,
      skills: rawSkills is List
          ? rawSkills.map((e) => e.toString()).toList()
          : const [],
      rate: (json['rate'] as num?)?.toInt() ?? 0,
      area: json['area']?.toString() ?? '',
      bio: json['bio']?.toString() ?? '',
      isVerified: json['isVerified'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'category': category.apiValue,
      'skills': skills,
      'rate': rate,
      'area': area,
      'bio': bio,
      'isVerified': isVerified,
    };
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.createdAt,
    this.workerProfile,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final DateTime createdAt;
  final WorkerProfileSummary? workerProfile;

  bool get isVerifiedWorker => workerProfile?.isVerified == true;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final profileJson = json['workerProfile'];
    return UserModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      role: UserRole.fromApi(json['role']?.toString()) ?? UserRole.customer,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      workerProfile: profileJson is Map<String, dynamic>
          ? WorkerProfileSummary.fromJson(profileJson)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'role': role.apiValue,
      'createdAt': createdAt.toIso8601String(),
      'workerProfile': workerProfile?.toJson(),
    };
  }
}

class AuthResult {
  const AuthResult({
    required this.user,
    required this.token,
  });

  final UserModel user;
  final String token;
}
