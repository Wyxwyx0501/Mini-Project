import 'package:campus_activities/models/user_role.dart';
import 'package:campus_activities/screens/home_shell.dart';
import 'package:campus_activities/widgets/activity_reminder_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('participant reminder settings remain selected across tabs', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'participant-test',
            username: 'participant',
            role: UserRole.participant,
          ),
          onSignOut: () async {},
        ),
      ),
    );

    await tester.tap(find.text('My Events'));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityReminderSettings), findsWidgets);

    final firstActivity = find.byType(ActivityReminderSettings).first;
    final daySwitch = find.descendant(
      of: firstActivity,
      matching: find.byKey(const Key('remind-24h')),
    );
    await tester.ensureVisible(daySwitch);
    await tester.tap(daySwitch);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(daySwitch).value, isFalse);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Events'));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(daySwitch).value, isFalse);
  });
}
