import 'package:campus_activities/widgets/activity_reminder_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reminder settings allow changing and disabling offsets', (
    tester,
  ) async {
    List<Duration>? selectedOffsets;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ActivityReminderSettings(
            activityTitle: 'Campus Jazz',
            onChanged: (offsets) => selectedOffsets = offsets,
          ),
        ),
      ),
    );

    expect(
      tester.widget<SwitchListTile>(find.byKey(const Key('remind-24h'))).value,
      isTrue,
    );
    expect(
      tester.widget<SwitchListTile>(find.byKey(const Key('remind-1h'))).value,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('remind-24h')));
    await tester.pump();
    expect(selectedOffsets, [const Duration(hours: 1)]);

    await tester.tap(find.byKey(const Key('remind-2h')));
    await tester.pump();
    expect(selectedOffsets, [
      const Duration(hours: 2),
      const Duration(hours: 1),
    ]);

    await tester.tap(find.byKey(const Key('remind-2h')));
    await tester.tap(find.byKey(const Key('remind-1h')));
    await tester.pump();
    expect(selectedOffsets, isEmpty);
  });
}
