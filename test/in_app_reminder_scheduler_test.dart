import 'package:campus_activities/services/in_app_reminder_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a due reminder is delivered once while the app is open', (
    tester,
  ) async {
    final start = DateTime.utc(2026, 12, 5, 12);
    var now = start.subtract(const Duration(hours: 1, seconds: 2));
    final alerts = <InAppReminder>[];
    final scheduler = InAppReminderScheduler(
      now: () => now,
      onReminder: alerts.add,
    );
    addTearDown(scheduler.dispose);
    final schedule = ReminderSchedule(
      activityId: 'activity-1',
      activityTitle: 'Campus Jazz',
      activityStart: start,
      offsets: const [Duration(hours: 1)],
    );

    scheduler.update([schedule]);
    now = now.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(alerts, hasLength(1));
    expect(alerts.single.activityId, 'activity-1');

    scheduler.update([schedule]);
    await tester.pump(const Duration(seconds: 3));
    expect(alerts, hasLength(1));
  });

  testWidgets('turning reminders off or removing registration cancels timers', (
    tester,
  ) async {
    final start = DateTime.utc(2026, 12, 5, 12);
    var now = start.subtract(const Duration(hours: 1, seconds: 2));
    final alerts = <InAppReminder>[];
    final scheduler = InAppReminderScheduler(
      now: () => now,
      onReminder: alerts.add,
    );
    addTearDown(scheduler.dispose);
    final schedule = ReminderSchedule(
      activityId: 'activity-1',
      activityTitle: 'Campus Jazz',
      activityStart: start,
      offsets: const [Duration(hours: 1)],
    );

    scheduler.update([schedule]);
    scheduler.update([]); // Registration was removed.
    now = now.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(alerts, isEmpty);

    now = start.subtract(const Duration(hours: 1, seconds: 2));
    scheduler.update([schedule]);
    scheduler.update([
      ReminderSchedule(
        activityId: schedule.activityId,
        activityTitle: schedule.activityTitle,
        activityStart: schedule.activityStart,
        offsets: const [],
      ),
    ]);
    now = now.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    expect(alerts, isEmpty);
  });

  testWidgets('a suspended tab does not deliver an expired reminder', (
    tester,
  ) async {
    final start = DateTime.utc(2026, 12, 5, 12);
    var now = start.subtract(const Duration(hours: 1, seconds: 2));
    final alerts = <InAppReminder>[];
    final scheduler = InAppReminderScheduler(
      now: () => now,
      onReminder: alerts.add,
    );
    addTearDown(scheduler.dispose);
    scheduler.update([
      ReminderSchedule(
        activityId: 'activity-1',
        activityTitle: 'Campus Jazz',
        activityStart: start,
        offsets: const [Duration(hours: 1)],
      ),
    ]);

    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(seconds: 2));
    expect(alerts, isEmpty);
  });
}
