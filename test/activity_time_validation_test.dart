import 'package:campus_activities/data/mock_data.dart';
import 'package:campus_activities/screens/organizer_activity_form.dart';
import 'package:campus_activities/services/campus_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('activity modification cannot submit an invalid time range', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var submitted = false;
    final invalidActivity = mockActivities.first.copyWith(
      startTime: '2026-12-10T16:00:00',
      endTime: '2026-12-10T14:00:00',
      registrationDeadline: '2026-12-09T23:59:00',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OrganizerActivityFormView(
            initialActivity: invalidActivity,
            submitLabel: 'Resubmit for review',
            onSubmit: (_) => submitted = true,
            service: MockCampusService(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('submit-activity-button')));
    await tester.tap(find.byKey(const Key('submit-activity-button')));
    await tester.pump();

    expect(find.text('End time must be after the start time.'), findsOneWidget);
    expect(submitted, isFalse);
  });
}
