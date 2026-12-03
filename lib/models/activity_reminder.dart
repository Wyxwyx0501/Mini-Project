List<DateTime> upcomingReminderTimes({
  required DateTime activityStart,
  required DateTime now,
  bool enabled = true,
  List<Duration> offsets = const [Duration(hours: 24), Duration(hours: 1)],
}) {
  if (!enabled) return [];

  final times =
      offsets
          .map(activityStart.subtract)
          .where((time) => time.isAfter(now))
          .toSet()
          .toList()
        ..sort();

  return times;
}
