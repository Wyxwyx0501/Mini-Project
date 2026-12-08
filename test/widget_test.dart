import 'package:campus_activities/app.dart';
import 'package:campus_activities/data/mock_data.dart';
import 'package:campus_activities/models/user_role.dart';
import 'package:campus_activities/screens/home_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the English login experience', (tester) async {
    await tester.pumpWidget(
      CampusActivitiesApp(authService: MockAuthService()),
    );

    expect(find.text('Welcome to Campus Activities'), findsOneWidget);
    expect(find.text('Choose your role'), findsOneWidget);
    expect(find.byKey(const Key('username-field')), findsOneWidget);
    expect(find.byKey(const Key('password-field')), findsOneWidget);
    expect(find.text('Participant'), findsWidgets);
  });

  testWidgets('participant can sign in with the matching demo account', (
    tester,
  ) async {
    await tester.pumpWidget(
      CampusActivitiesApp(authService: MockAuthService()),
    );
    await tester.enterText(
      find.byKey(const Key('username-field')),
      'participant',
    );
    await tester.enterText(find.byKey(const Key('password-field')), 'demo123');
    await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('Explore campus events'), findsOneWidget);
    expect(find.text('Campus Activities'), findsOneWidget);
  });

  testWidgets('a mismatched role returns the generic account error', (
    tester,
  ) async {
    await tester.pumpWidget(
      CampusActivitiesApp(authService: MockAuthService()),
    );
    await tester.enterText(
      find.byKey(const Key('username-field')),
      'organizer',
    );
    await tester.enterText(find.byKey(const Key('password-field')), 'demo123');
    await tester.ensureVisible(find.byKey(const Key('sign-in-button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('sign-in-button')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.text('Incorrect account or password.'), findsOneWidget);
  });

  testWidgets('web scan page directs participants to mobile', (tester) async {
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
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();

    expect(find.text('Scan on mobile'), findsOneWidget);
    expect(
      find.text(
        'QR code scanning is not available on the web. Please use the mobile app to scan an activity code.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('participant can apply to a club with a selected position', (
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

    await tester.tap(find.text('My Clubs'));
    await tester.pumpAndSettle();
    expect(find.text('My clubs'), findsOneWidget);
    expect(find.text('Green Campus Collective'), findsWidgets);
    expect(find.text('Your role · Club Member'), findsOneWidget);

    await tester.tap(find.text('Join Clubs'));
    await tester.pumpAndSettle();
    expect(find.text('Campus Robotics Society'), findsWidgets);

    await tester.tap(find.byKey(const Key('join-club-club-001')));
    await tester.pumpAndSettle();
    expect(find.text('Choose a club role'), findsOneWidget);
    expect(find.byKey(const Key('club-position-field')), findsOneWidget);
    await tester.tap(find.byKey(const Key('club-position-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Department Manager').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('submit-club-application-button')));
    await tester.pumpAndSettle();

    expect(find.text('Application sent'), findsOneWidget);
    expect(find.text('Requested role · Department Manager'), findsOneWidget);
  });

  testWidgets('organizer can review club applicants and manage members', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'organizer-test',
            username: 'organizer',
            role: UserRole.organizer,
          ),
          onSignOut: () async {},
        ),
      ),
    );

    await tester.tap(find.text('My Club'));
    await tester.pumpAndSettle();
    expect(find.text('My club'), findsOneWidget);
    expect(find.byKey(const Key('club-name-display')), findsOneWidget);
    expect(find.byKey(const Key('club-name-field')), findsNothing);
    expect(find.byKey(const Key('club-description-field')), findsOneWidget);
    expect(find.text('Location'), findsNothing);

    await tester.tap(find.text('Member management (3)'));
    await tester.pumpAndSettle();
    expect(find.text('New member applications'), findsOneWidget);
    expect(find.text('20261103 · Club Member'), findsOneWidget);
    await tester.ensureVisible(find.text('Approve').first);
    await tester.tap(find.text('Approve').first);
    await tester.pumpAndSettle();

    expect(find.text('Member management (2)'), findsOneWidget);
    expect(find.text('Mia Sun'), findsOneWidget);
  });

  testWidgets('rejected organizer activity shows feedback and modification', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'organizer-test',
            username: 'organizer',
            role: UserRole.organizer,
          ),
          onSignOut: () async {},
        ),
      ),
    );
    await tester.tap(find.text('My Activities'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rejected (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('International Food Fair'));
    await tester.pumpAndSettle();

    expect(find.text('Reviewer feedback'), findsOneWidget);
    expect(find.text('Modify activity'), findsOneWidget);
    expect(find.text('28/30'), findsNothing);

    await tester.tap(find.byKey(const Key('modify-activity-button')));
    await tester.pumpAndSettle();
    expect(find.text('Modify activity'), findsOneWidget);
    expect(find.byKey(const Key('activity-title-field')), findsOneWidget);
  });

  testWidgets('pending organizer activity only allows withdrawal', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'organizer-test',
            username: 'organizer',
            role: UserRole.organizer,
          ),
          onSignOut: () async {},
        ),
      ),
    );
    await tester.tap(find.text('My Activities'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pending (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Green Campus Action Lab'));
    await tester.pumpAndSettle();

    expect(find.text('Withdraw application'), findsOneWidget);
    expect(find.byKey(const Key('cancel-activity-button')), findsOneWidget);
    expect(find.text('Modify activity'), findsNothing);
    expect(find.byKey(const Key('modify-activity-button')), findsNothing);

    await tester.tap(find.byKey(const Key('cancel-activity-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-cancel-activity-button')));
    await tester.pump();
    expect(find.text('Withdrawing...'), findsOneWidget);
    final withdrawButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('cancel-activity-button')),
    );
    expect(withdrawButton.onPressed, isNull);
    await tester.pumpAndSettle();

    expect(find.text('Green Campus Action Lab'), findsNothing);
    expect(find.text('Pending (1)'), findsOneWidget);
  });

  testWidgets('reviewer can approve clear venues and must explain rejection', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'reviewer-test',
            username: 'reviewer',
            role: UserRole.reviewer,
          ),
          onSignOut: () async {},
        ),
      ),
    );

    await tester.tap(find.text('Approvals'));
    await tester.pumpAndSettle();
    expect(find.text('Activity approvals'), findsOneWidget);
    expect(find.text('Pending (4)'), findsOneWidget);

    await tester.tap(find.text('Green Campus Action Lab'));
    await tester.pumpAndSettle();
    expect(find.text('No conflicts found'), findsOneWidget);
    expect(
      find.text(
        '${mockActivities[3].participants}/${mockActivities[3].capacity}',
      ),
      findsNothing,
    );
    await tester.ensureVisible(find.byKey(const Key('approve-review-button')));
    await tester.tap(find.byKey(const Key('approve-review-button')));
    await tester.pumpAndSettle();
    expect(find.text('Pending (3)'), findsOneWidget);
    expect(find.text('Reviewed (1)'), findsOneWidget);

    await tester.tap(find.text('Coding for Community'));
    await tester.pumpAndSettle();
    expect(find.text('Venue conflict detected'), findsOneWidget);
    final approveButton = tester.widget<FilledButton>(
      find.byKey(const Key('approve-review-button')),
    );
    expect(approveButton.onPressed, isNull);

    await tester.ensureVisible(find.byKey(const Key('reject-review-button')));
    await tester.tap(find.byKey(const Key('reject-review-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-rejection-button')));
    await tester.pump();
    expect(find.text('A rejection reason is required.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('rejection-reason-field')),
      'Please choose another venue before resubmitting.',
    );
    await tester.tap(find.byKey(const Key('confirm-rejection-button')));
    await tester.pumpAndSettle();
    expect(find.text('Pending (2)'), findsOneWidget);
    expect(find.text('Reviewed (2)'), findsOneWidget);
  });

  testWidgets('administrator can manage accounts in mock preview mode', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'admin-001',
            username: 'administrator',
            role: UserRole.administrator,
          ),
          onSignOut: () async {},
        ),
      ),
    );

    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('Account management'), findsOneWidget);
    expect(find.text('Total accounts'), findsOneWidget);
    expect(find.text('System Administrator'), findsOneWidget);

    await tester.tap(find.byKey(const Key('create-account-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('admin-username-field')),
      'new.student',
    );
    await tester.enterText(
      find.byKey(const Key('admin-display-name-field')),
      'New Student',
    );
    await tester.enterText(
      find.byKey(const Key('admin-password-field')),
      'temporary123',
    );
    await tester.enterText(
      find.byKey(const Key('admin-student-id-field')),
      '2026001099',
    );
    await tester.tap(find.byKey(const Key('save-account-button')));
    await tester.pumpAndSettle();

    expect(find.text('New Student'), findsOneWidget);
    expect(find.text('@new.student'), findsOneWidget);
  });

  testWidgets('administrator cannot create two organizers for one club', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShell(
          session: const AuthSession(
            userId: 'admin-001',
            username: 'administrator',
            role: UserRole.administrator,
          ),
          onSignOut: () async {},
        ),
      ),
    );

    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('create-account-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('admin-username-field')),
      'duplicate.organizer',
    );
    await tester.enterText(
      find.byKey(const Key('admin-display-name-field')),
      'Duplicate Organizer',
    );
    await tester.enterText(
      find.byKey(const Key('admin-password-field')),
      'temporary123',
    );
    await tester.tap(find.byKey(const Key('admin-role-field')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Organizer').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('admin-club-name-field')),
      '  design society  ',
    );
    await tester.tap(find.byKey(const Key('save-account-button')));
    await tester.pumpAndSettle();

    expect(
      find.text('This club already has an organizer account.'),
      findsOneWidget,
    );
    expect(find.text('@duplicate.organizer'), findsNothing);
  });

  testWidgets(
    'new organizer requires confirmation and existing club is locked',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: HomeShell(
            session: const AuthSession(
              userId: 'admin-001',
              username: 'administrator',
              role: UserRole.administrator,
            ),
            onSignOut: () async {},
          ),
        ),
      );

      await tester.tap(find.text('Accounts'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('create-account-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('admin-username-field')),
        'art.club',
      );
      await tester.enterText(
        find.byKey(const Key('admin-display-name-field')),
        'Art Club Organizer',
      );
      await tester.enterText(
        find.byKey(const Key('admin-password-field')),
        'temporary123',
      );
      await tester.tap(find.byKey(const Key('admin-role-field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Organizer').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('admin-club-name-field')),
        'Art Club',
      );
      await tester.tap(find.byKey(const Key('save-account-button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Create this organizer account and a new club?'),
        findsOneWidget,
      );
      expect(find.text('@art.club'), findsNothing);
      await tester.tap(find.byKey(const Key('confirm-account-action-button')));
      await tester.pumpAndSettle();
      expect(find.text('@art.club'), findsOneWidget);

      await tester.tap(find.byKey(const Key('edit-account-organizer-001')));
      await tester.pumpAndSettle();
      final roleField = tester.widget<DropdownButtonFormField<UserRole>>(
        find.byKey(const Key('admin-role-field')),
      );
      final clubEditable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(const Key('admin-club-name-field')),
          matching: find.byType(EditableText),
        ),
      );
      expect(roleField.onChanged, isNull);
      expect(clubEditable.readOnly, isTrue);
    },
  );
}
