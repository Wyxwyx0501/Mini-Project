import 'package:campus_activities/app.dart';
import 'package:campus_activities/data/mock_data.dart';
import 'package:campus_activities/models/organizer_activity.dart';
import 'package:campus_activities/screens/organizer_activity_detail_screen.dart';
import 'package:campus_activities/screens/activity_detail_screen.dart';
import 'package:campus_activities/services/campus_service.dart';
import 'package:campus_activities/widgets/activity_qr_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> showActivity(
  WidgetTester tester,
  ActivityReviewStatus status,
) async {
  await tester.binding.setSurfaceSize(const Size(1280, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    MaterialApp(
      home: OrganizerActivityDetailScreen(
        record: OrganizerActivityRecord(
          activity: mockActivities[0],
          status: status,
        ),
        onActivityUpdated: (_) {},
        onActivityCancelled: (_) {},
        onNavigate: (_) {},
        service: MockCampusService(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
}

void main() {
  test('QR link points to the correct activity', () {
    final uri = activityDetailUri(
      'activity-1',
      baseUri: Uri.parse('https://example.org/'),
    );

    expect(uri.scheme, 'https');
    expect(uri.queryParameters['activityId'], 'activity-1');
  });
  testWidgets('approved activity shows its QR code', (tester) async {
    await showActivity(tester, ActivityReviewStatus.approved);

    expect(find.byType(ActivityQrCard), findsOneWidget);
  });

  testWidgets('pending activity does not show a QR code', (tester) async {
    await showActivity(tester, ActivityReviewStatus.pending);

    expect(find.byType(ActivityQrCard), findsNothing);
  });

  testWidgets('QR link opens its activity after participant signs in', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      CampusActivitiesApp(
        authService: MockAuthService(),
        campusService: MockCampusService(),
        initialActivityId: mockActivities[0].id,
      ),
    );

    expect(find.byType(ActivityDetailScreen), findsNothing);
    await tester.enterText(
      find.byKey(const Key('username-field')),
      'participant',
    );
    await tester.enterText(find.byKey(const Key('password-field')), 'demo123');
    await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.byType(ActivityDetailScreen), findsOneWidget);
    expect(find.byType(ActivityQrCard), findsOneWidget);
    expect(find.byKey(const Key('activity-qr-link')), findsOneWidget);
  });
}
