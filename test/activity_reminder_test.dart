import 'package:flutter_test/flutter_test.dart';

import 'package:campus_activities/models/activity_reminder.dart';

void main() {
  final start = DateTime.utc(2026, 12, 5, 18);

  test('开始前超过24小时，保留两次提醒', () {
    final now = DateTime.utc(2026, 12, 4, 17);
    expect(upcomingReminderTimes(activityStart: start, now: now), [
      DateTime.utc(2026, 12, 4, 18),
      DateTime.utc(2026, 12, 5, 17),
    ]);
  });

  test('24小时提醒已过，只保留1小时提醒', () {
    final now = DateTime.utc(2026, 12, 5, 16);
    expect(upcomingReminderTimes(activityStart: start, now: now), [
      DateTime.utc(2026, 12, 5, 17),
    ]);
  });

  test('活动已开始，不再安排提醒', () {
    expect(upcomingReminderTimes(activityStart: start, now: start), isEmpty);
  });
  test('关闭提醒后不安排时间', () {
    expect(
      upcomingReminderTimes(
        activityStart: start,
        now: DateTime.utc(2026, 12, 4, 17),
        enabled: false,
      ),
      isEmpty,
    );
  });

  test('可以改为活动开始前2小时提醒', () {
    expect(
      upcomingReminderTimes(
        activityStart: start,
        now: DateTime.utc(2026, 12, 5, 14),
        offsets: [const Duration(hours: 2)],
      ),
      [DateTime.utc(2026, 12, 5, 16)],
    );
  });
}
