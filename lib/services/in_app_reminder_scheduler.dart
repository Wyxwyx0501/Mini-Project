import 'dart:async';

import '../models/activity_reminder.dart';

class InAppReminder {
  const InAppReminder({
    required this.activityId,
    required this.activityTitle,
    required this.activityStart,
    required this.offset,
  });

  final String activityId;
  final String activityTitle;
  final DateTime activityStart;
  final Duration offset;
}

class ReminderSchedule {
  const ReminderSchedule({
    required this.activityId,
    required this.activityTitle,
    required this.activityStart,
    required this.offsets,
  });

  final String activityId;
  final String activityTitle;
  final DateTime activityStart;
  final List<Duration> offsets;
}

/// Shows reminders only while the app is running. A new update replaces all
/// pending timers, so removed registrations and changed times cannot fire.
class InAppReminderScheduler {
  InAppReminderScheduler({required this.onReminder, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final void Function(InAppReminder reminder) onReminder;
  final DateTime Function() _now;
  final Map<String, Timer> _timers = {};
  final Set<String> _delivered = {};

  void update(Iterable<ReminderSchedule> schedules) {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();

    final currentTime = _now();
    for (final schedule in schedules) {
      final upcoming = upcomingReminderTimes(
        activityStart: schedule.activityStart,
        now: currentTime,
        offsets: schedule.offsets,
      ).toSet();
      for (final offset in schedule.offsets.toSet()) {
        final due = schedule.activityStart.subtract(offset);
        if (!upcoming.contains(due)) continue;
        final key =
            '${schedule.activityId}:${schedule.activityStart.microsecondsSinceEpoch}:${offset.inMicroseconds}';
        if (_delivered.contains(key) || _timers.containsKey(key)) continue;
        _timers[key] = Timer(due.difference(currentTime), () {
          _timers.remove(key);
          final firedAt = _now();
          // Browser tabs may suspend timers. Never deliver an old alert later.
          if (firedAt.isBefore(due) ||
              firedAt.isAfter(due.add(const Duration(minutes: 1))) ||
              !firedAt.isBefore(schedule.activityStart) ||
              !_delivered.add(key)) {
            return;
          }
          onReminder(
            InAppReminder(
              activityId: schedule.activityId,
              activityTitle: schedule.activityTitle,
              activityStart: schedule.activityStart,
              offset: offset,
            ),
          );
        });
      }
    }
  }

  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }
}
