import 'dart:typed_data';

enum RegistrationState { available, registered, full, closed, unavailable }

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
    this.venueId,
    this.startTime,
    this.endTime,
    this.registrationDeadline,
    this.posterUrl,
    this.posterBytes,
    this.posterFileName,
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
  final String? venueId;
  final String? startTime;
  final String? endTime;
  final String? registrationDeadline;
  final String? posterUrl;
  final Uint8List? posterBytes;
  final String? posterFileName;

  Activity copyWith({
    String? title,
    String? time,
    String? location,
    String? category,
    String? description,
    String? organizer,
    String? coordinator,
    String? schedule,
    int? participants,
    int? capacity,
    RegistrationState? registrationState,
    String? venueId,
    String? startTime,
    String? endTime,
    String? registrationDeadline,
    String? posterUrl,
    Uint8List? posterBytes,
    String? posterFileName,
  }) {
    return Activity(
      id: id,
      title: title ?? this.title,
      time: time ?? this.time,
      location: location ?? this.location,
      category: category ?? this.category,
      description: description ?? this.description,
      organizer: organizer ?? this.organizer,
      coordinator: coordinator ?? this.coordinator,
      schedule: schedule ?? this.schedule,
      participants: participants ?? this.participants,
      capacity: capacity ?? this.capacity,
      registrationState: registrationState ?? this.registrationState,
      paletteIndex: paletteIndex,
      venueId: venueId ?? this.venueId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      registrationDeadline: registrationDeadline ?? this.registrationDeadline,
      posterUrl: posterUrl ?? this.posterUrl,
      posterBytes: posterBytes ?? this.posterBytes,
      posterFileName: posterFileName ?? this.posterFileName,
    );
  }
}

class ActivityRegistration {
  const ActivityRegistration({
    required this.id,
    required this.status,
    required this.registeredAt,
    required this.activity,
  });

  final String id;
  final String status;
  final String registeredAt;
  final Activity activity;
}
