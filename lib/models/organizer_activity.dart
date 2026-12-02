import 'activity.dart';

enum ActivityReviewStatus { approved, rejected, pending }

extension ActivityReviewStatusDetails on ActivityReviewStatus {
  String get label => switch (this) {
    ActivityReviewStatus.approved => 'Approved',
    ActivityReviewStatus.rejected => 'Rejected',
    ActivityReviewStatus.pending => 'Pending',
  };
}

class ParticipantEntry {
  const ParticipantEntry({
    required this.name,
    required this.studentId,
    required this.registeredAt,
  });

  final String name;
  final String studentId;
  final String registeredAt;
}

class OrganizerActivityRecord {
  const OrganizerActivityRecord({
    required this.activity,
    required this.status,
    this.reviewerComment,
    this.registrations = const [],
  });

  final Activity activity;
  final ActivityReviewStatus status;
  final String? reviewerComment;
  final List<ParticipantEntry> registrations;

  OrganizerActivityRecord copyWith({
    Activity? activity,
    ActivityReviewStatus? status,
    String? reviewerComment,
    List<ParticipantEntry>? registrations,
  }) {
    return OrganizerActivityRecord(
      activity: activity ?? this.activity,
      status: status ?? this.status,
      reviewerComment: reviewerComment ?? this.reviewerComment,
      registrations: registrations ?? this.registrations,
    );
  }
}
