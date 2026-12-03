List<DateTime> upcomingReminderTimes({
  required DateTime activityStart,
  required DateTime now,
}) {
  final reminderTimes = [
    activityStart.subtract(const Duration(hours: 24)),
    activityStart.subtract(const Duration(hours: 1)),
  ];

  return reminderTimes.where((time) => time.isAfter(now)).toList();
}