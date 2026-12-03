import '../models/activity.dart';
import '../models/organizer_activity.dart';
import '../models/review_record.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';

class MockAuthService implements AuthService {
  static const String demoPassword = 'demo123';

  static final Map<String, UserRole> _accounts = {
    'participant': UserRole.participant,
    'organizer': UserRole.organizer,
    'reviewer': UserRole.reviewer,
    'administrator': UserRole.administrator,
  };

  @override
  Future<AuthSession?> signIn({
    required String username,
    required String password,
    required UserRole expectedRole,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 420));
    final normalizedUsername = username.trim().toLowerCase();
    final actualRole = _accounts[normalizedUsername];
    if (password != demoPassword || actualRole != expectedRole) {
      return null;
    }
    return AuthSession(
      userId: 'demo-${actualRole!.apiValue.toLowerCase()}',
      username: normalizedUsername,
      role: actualRole,
    );
  }

  @override
  Future<void> signOut(AuthSession session) async {}

  @override
  void close() {}
}

final List<Activity> mockActivities = List<Activity>.generate(48, (index) {
  const titles = [
    'Design Sprint for Better Campus Life',
    'Robotics Demo Night',
    'Campus Jazz Under the Stars',
    'Green Campus Action Lab',
    'Public Speaking Practice Room',
    'Golden Hour Photography Walk',
    'International Food Fair',
    'Beginner Badminton Social',
    'Volunteer Tutoring Orientation',
    'Independent Film Screening',
    'Career Coffee Chat',
    'Coding for Community',
    'Weekend Ceramics Workshop',
    'Debate Society Open House',
    'Astronomy Night on the Lawn',
    'Acoustic Songwriting Circle',
    'Campus History Walking Tour',
    'Creative Writing Studio',
    'Table Tennis Friendly Match',
    'Student Startup Mixer',
    'Mindful Morning Yoga',
    'Board Game Exchange',
    'Community Garden Workday',
    'First Aid Skills Workshop',
  ];
  const locations = [
    'Innovation Hall · Room 204',
    'Engineering Center · Atrium',
    'South Lawn Stage',
    'Student Center · Studio B',
    'Library · Collaboration Room',
    'East Gate Meeting Point',
    'Central Campus Square',
    'Sports Center · Court 3',
  ];
  const categories = [
    'Workshop',
    'Technology',
    'Music',
    'Community',
    'Skills',
    'Arts',
    'Culture',
    'Sports',
  ];
  const times = [
    'Dec 02 · 14:00–16:00',
    'Dec 03 · 18:30–20:30',
    'Dec 05 · 19:00–21:00',
    'Dec 06 · 10:00–12:00',
    'Dec 08 · 15:30–17:00',
    'Dec 10 · 16:00–18:00',
    'Dec 12 · 11:00–15:00',
    'Dec 13 · 09:30–11:30',
  ];
  const startDays = [2, 3, 5, 6, 8, 10, 12, 13];
  const startHours = [14, 18, 19, 10, 15, 16, 11, 9];
  const startMinutes = [0, 30, 0, 0, 30, 0, 0, 30];
  final capacity = 30 + (index % 6) * 10;
  final isFull = index % 9 == 8;
  final isRegistered = !isFull && index % 7 == 5;
  final title = titles[index % titles.length];
  return Activity(
    id: 'activity-${index + 1}',
    title: index < titles.length
        ? title
        : '$title · Session ${index ~/ 24 + 1}',
    time: times[index % times.length],
    startTime: DateTime(
      2026,
      12,
      startDays[index % startDays.length],
      startHours[index % startHours.length],
      startMinutes[index % startMinutes.length],
    ),
    location: locations[index % locations.length],
    category: categories[index % categories.length],
    description:
        'Meet students from across campus for a welcoming, hands-on event. '
        'No previous experience is required, and all materials will be provided. '
        'The session is designed to make it easy to learn, contribute, and connect with new people.',
    organizer: '${categories[index % categories.length]} Student Collective',
    coordinator: [
      'Maya Chen',
      'Daniel Wu',
      'Sophia Lin',
      'Ethan Zhang',
    ][index % 4],
    schedule:
        'Check-in opens 20 minutes before the event. We will begin with a short introduction, '
        'continue with the main activity in small groups, and finish with an open networking session and closing notes.',
    participants: isFull ? capacity : 8 + (index * 7) % (capacity - 8),
    capacity: capacity,
    registrationState: isFull
        ? RegistrationState.full
        : isRegistered
        ? RegistrationState.registered
        : RegistrationState.available,
    paletteIndex: index % 6,
  );
});

final List<OrganizerActivityRecord> mockOrganizerActivities = [
  OrganizerActivityRecord(
    activity: mockActivities[0],
    status: ActivityReviewStatus.approved,
    registrations: _mockParticipants(mockActivities[0].participants, 0),
  ),
  OrganizerActivityRecord(
    activity: mockActivities[2],
    status: ActivityReviewStatus.approved,
    registrations: _mockParticipants(mockActivities[2].participants, 30),
  ),
  OrganizerActivityRecord(
    activity: mockActivities[6],
    status: ActivityReviewStatus.rejected,
    reviewerComment: 'Please clarify the food safety plan and upload a poster that includes the final venue and event time.',
  ),
  OrganizerActivityRecord(
    activity: mockActivities[9],
    status: ActivityReviewStatus.rejected,
    reviewerComment: 'The requested screening room is already reserved. Please choose another venue or adjust the start time.',
  ),
  OrganizerActivityRecord(
    activity: mockActivities[3],
    status: ActivityReviewStatus.pending,
  ),
  OrganizerActivityRecord(
    activity: mockActivities[11],
    status: ActivityReviewStatus.pending,
  ),
];

List<ParticipantEntry> _mockParticipants(int count, int seed) {
  const firstNames = [
    'Olivia',
    'Noah',
    'Emma',
    'Lucas',
    'Ava',
    'Liam',
    'Mia',
    'Ethan',
  ];
  const lastNames = ['Wang', 'Liu', 'Zhao', 'Xu', 'Zhou', 'Sun', 'Chen', 'Lin'];
  return List<ParticipantEntry>.generate(count, (index) {
    final number = seed + index;
    return ParticipantEntry(
      name:
          '${firstNames[number % firstNames.length]} '
          '${lastNames[(number * 3) % lastNames.length]}',
      studentId: '2026${(1024 + number).toString().padLeft(4, '0')}',
      registeredAt: 'Nov ${24 + number % 4} · ${9 + number % 8}:18',
    );
  });
}

final List<ReviewRecord> mockReviewQueue = [
  ReviewRecord(
    id: 'review-001',
    activity: mockActivities[3],
    submittedAt: 'Nov 28 · 09:35',
    hasPoster: true,
    hasVenueConflict: false,
  ),
  ReviewRecord(
    id: 'review-002',
    activity: mockActivities[11],
    submittedAt: 'Nov 28 · 11:10',
    hasPoster: true,
    hasVenueConflict: true,
    conflictMessage: 'Innovation Hall · Room 204 is already reserved from 14:30 to 16:30 by Robotics Society.',
  ),
  ReviewRecord(
    id: 'review-003',
    activity: mockActivities[13],
    submittedAt: 'Nov 28 · 14:45',
    hasPoster: false,
    hasVenueConflict: false,
  ),
  ReviewRecord(
    id: 'review-004',
    activity: mockActivities[20],
    submittedAt: 'Nov 29 · 08:20',
    hasPoster: false,
    hasVenueConflict: true,
    conflictMessage: 'Library · Collaboration Room is unavailable during the requested setup period.',
  ),
];
