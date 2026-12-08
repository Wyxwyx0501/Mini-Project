import 'dart:typed_data';

enum ClubPosition { member, departmentManager, clubManager }

extension ClubPositionDetails on ClubPosition {
  String get label => switch (this) {
    ClubPosition.member => 'Club Member',
    ClubPosition.departmentManager => 'Department Manager',
    ClubPosition.clubManager => 'Club Manager',
  };

  String get apiValue => switch (this) {
    ClubPosition.member => 'CLUB_MEMBER',
    ClubPosition.departmentManager => 'DEPARTMENT_MANAGER',
    ClubPosition.clubManager => 'CLUB_MANAGER',
  };
}

enum ClubApplicationState { available, pending, joined, full, closed }

class ClubRecruitment {
  const ClubRecruitment({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.advisor,
    required this.members,
    required this.capacity,
    required this.paletteIndex,
    this.applicationState = ClubApplicationState.available,
    this.requestedPosition,
    this.posterUrl,
    this.posterBytes,
    this.posterFileName,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final String advisor;
  final int members;
  final int capacity;
  final int paletteIndex;
  final ClubApplicationState applicationState;
  final ClubPosition? requestedPosition;
  final String? posterUrl;
  final Uint8List? posterBytes;
  final String? posterFileName;

  String get displayName {
    final words = name.trim().split(RegExp(r'[_\s]+'));
    return words
        .where((word) => word.isNotEmpty)
        .map(
          (word) =>
              '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  ClubRecruitment copyWith({
    String? name,
    String? category,
    String? description,
    String? advisor,
    int? members,
    int? capacity,
    ClubApplicationState? applicationState,
    ClubPosition? requestedPosition,
    String? posterUrl,
    Uint8List? posterBytes,
    String? posterFileName,
  }) {
    return ClubRecruitment(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      advisor: advisor ?? this.advisor,
      members: members ?? this.members,
      capacity: capacity ?? this.capacity,
      paletteIndex: paletteIndex,
      applicationState: applicationState ?? this.applicationState,
      requestedPosition: requestedPosition ?? this.requestedPosition,
      posterUrl: posterUrl ?? this.posterUrl,
      posterBytes: posterBytes ?? this.posterBytes,
      posterFileName: posterFileName ?? this.posterFileName,
    );
  }
}

class ClubMember {
  const ClubMember({
    this.id = '',
    required this.studentId,
    required this.name,
    required this.position,
  });

  final String id;
  final String studentId;
  final String name;
  final ClubPosition position;
}

class ClubJoinRequest {
  const ClubJoinRequest({
    required this.id,
    required this.studentId,
    required this.name,
    required this.position,
    required this.appliedAt,
  });

  final String id;
  final String studentId;
  final String name;
  final ClubPosition position;
  final String appliedAt;
}

class OrganizerClubData {
  const OrganizerClubData({
    required this.club,
    required this.members,
    required this.requests,
  });

  final ClubRecruitment club;
  final List<ClubMember> members;
  final List<ClubJoinRequest> requests;
}
