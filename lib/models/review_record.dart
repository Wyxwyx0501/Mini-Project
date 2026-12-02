import 'activity.dart';

enum ReviewDecision { pending, approved, rejected }

extension ReviewDecisionDetails on ReviewDecision {
  String get label => switch (this) {
    ReviewDecision.pending => 'Pending',
    ReviewDecision.approved => 'Approved',
    ReviewDecision.rejected => 'Rejected',
  };
}

class ReviewRecord {
  const ReviewRecord({
    required this.id,
    required this.activity,
    required this.submittedAt,
    required this.hasPoster,
    required this.hasVenueConflict,
    this.conflictMessage,
    this.decision = ReviewDecision.pending,
    this.reviewerComment,
  });

  final String id;
  final Activity activity;
  final String submittedAt;
  final bool hasPoster;
  final bool hasVenueConflict;
  final String? conflictMessage;
  final ReviewDecision decision;
  final String? reviewerComment;

  ReviewRecord copyWith({
    Activity? activity,
    String? submittedAt,
    bool? hasPoster,
    bool? hasVenueConflict,
    String? conflictMessage,
    ReviewDecision? decision,
    String? reviewerComment,
  }) {
    return ReviewRecord(
      id: id,
      activity: activity ?? this.activity,
      submittedAt: submittedAt ?? this.submittedAt,
      hasPoster: hasPoster ?? this.hasPoster,
      hasVenueConflict: hasVenueConflict ?? this.hasVenueConflict,
      conflictMessage: conflictMessage ?? this.conflictMessage,
      decision: decision ?? this.decision,
      reviewerComment: reviewerComment ?? this.reviewerComment,
    );
  }
}
