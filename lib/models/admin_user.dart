import 'user_role.dart';

class AdminUserAccount {
  const AdminUserAccount({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.isActive,
    this.clubName,
    this.studentId,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String username;
  final String displayName;
  final UserRole role;
  final bool isActive;
  final String? clubName;
  final String? studentId;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  AdminUserAccount copyWith({
    String? username,
    String? displayName,
    UserRole? role,
    bool? isActive,
    String? clubName,
    String? studentId,
  }) {
    return AdminUserAccount(
      id: id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      clubName: clubName ?? this.clubName,
      studentId: studentId ?? this.studentId,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class AdminUserInput {
  const AdminUserInput({
    required this.username,
    required this.displayName,
    required this.role,
    this.password,
    this.clubName,
    this.studentId,
  });

  final String username;
  final String displayName;
  final UserRole role;
  final String? password;
  final String? clubName;
  final String? studentId;

  Map<String, dynamic> toJson() {
    return {
      'username': username,
      'displayName': displayName,
      'role': role.apiValue,
      if (password != null && password!.isNotEmpty) 'password': password,
      'clubName': role == UserRole.organizer ? clubName : null,
      'studentId': role == UserRole.participant ? studentId : null,
    };
  }
}
