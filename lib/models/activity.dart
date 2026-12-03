enum RegistrationState { available, registered, full }

class Activity {
  const Activity({
    required this.id,
    required this.title,
    required this.time,
    this.startTime,
    required this.location,
    required this.category,
    required this.description,
    required this.organizer,
    required this.coordinator,
    required this.schedule,
    required this.participants,
    required this.capacity,
    required this.registrationState,
    required this.paletteIndex,
  });

  final String id;
  final String title;
  final String time;

  /// Exact start instant used for reminders; [time] is display text only.
  final DateTime? startTime;
  final String location;
  final String category;
  final String description;
  final String organizer;
  final String coordinator;
  final String schedule;
  final int participants;
  final int capacity;
  final RegistrationState registrationState;
  final int paletteIndex;
}
