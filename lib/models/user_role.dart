import 'package:flutter/material.dart';

enum UserRole { participant, organizer, reviewer, administrator }

UserRole userRoleFromApiValue(String value) => switch (value.toUpperCase()) {
  'PARTICIPANT' => UserRole.participant,
  'ORGANIZER' => UserRole.organizer,
  'REVIEWER' => UserRole.reviewer,
  'ADMIN' || 'ADMINISTRATOR' => UserRole.administrator,
  _ => throw FormatException('Unknown user role: $value'),
};

extension UserRoleDetails on UserRole {
  String get label => switch (this) {
    UserRole.participant => 'Participant',
    UserRole.organizer => 'Organizer',
    UserRole.reviewer => 'Reviewer',
    UserRole.administrator => 'Administrator',
  };

  String get apiValue => switch (this) {
    UserRole.participant => 'PARTICIPANT',
    UserRole.organizer => 'ORGANIZER',
    UserRole.reviewer => 'REVIEWER',
    UserRole.administrator => 'ADMIN',
  };

  IconData get icon => switch (this) {
    UserRole.participant => Icons.school_outlined,
    UserRole.organizer => Icons.groups_2_outlined,
    UserRole.reviewer => Icons.fact_check_outlined,
    UserRole.administrator => Icons.admin_panel_settings_outlined,
  };
}

class AuthSession {
  const AuthSession({
    required this.userId,
    required this.username,
    required this.role,
    this.token = '',
  });

  final String userId;
  final String username;
  final UserRole role;
  final String token;
}
