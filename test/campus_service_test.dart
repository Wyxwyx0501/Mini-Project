import 'dart:convert';
import 'dart:typed_data';

import 'package:campus_activities/models/activity.dart';
import 'package:campus_activities/models/club.dart';
import 'package:campus_activities/models/user_role.dart';
import 'package:campus_activities/services/campus_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _session = AuthSession(
  userId: 'participant-001',
  username: 'participant',
  role: UserRole.participant,
  token: 'campus-token',
);

Map<String, dynamic> _activity({String state = 'AVAILABLE'}) => {
  'id': 'activity-001',
  'title': 'Campus Design Workshop',
  'description': 'A practical workshop.',
  'category': 'Workshop',
  'venueId': 'venue-001',
  'location': 'Innovation Hall · Room 204',
  'startTime': '2026-12-10T14:00:00+08:00',
  'endTime': '2026-12-10T16:00:00+08:00',
  'registrationDeadline': '2026-12-09T23:59:00+08:00',
  'capacity': 30,
  'registeredCount': state == 'REGISTERED' ? 9 : 8,
  'posterUrl': 'http://localhost:8080/uploads/activity-001.jpg',
  'organizer': {'id': 'organizer-001', 'clubName': 'Design Society'},
  'coordinatorName': 'Alex Chen',
  'schedule': 'Check-in and workshop.',
  'registrationState': state,
};

void main() {
  test(
    'activity details use JSON before the poster is uploaded separately',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        expect(request.headers['Authorization'], 'Bearer campus-token');
        if (request.url.path == '/api/activities') {
          expect(request.method, 'POST');
          expect(request.headers['content-type'], contains('application/json'));
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['venueId'], 'venue-001');
          expect(body['registrationDeadline'], '2026-12-09T23:59:00');
          expect(body.containsKey('poster'), isFalse);
          expect(body.containsKey('hasPoster'), isFalse);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {'id': 'activity-001'},
            }),
            201,
          );
        }
        expect(request.url.path, '/api/activities/activity-001/poster');
        expect(request.method, 'POST');
        expect(
          request.headers['content-type'],
          contains('multipart/form-data'),
        );
        expect(request.body, contains('name="poster"'));
        expect(request.body.toLowerCase(), contains('content-type: image/png'));
        return http.Response(
          jsonEncode({'success': true, 'data': _activity()}),
          200,
        );
      });
      final service = ApiCampusService(session: _session, client: client);
      final created = await service.createActivity(
        Activity(
          id: 'temporary',
          title: 'Campus Design Workshop',
          time: 'Dec 10',
          location: 'Innovation Hall · Room 204',
          category: 'Workshop',
          description: 'A practical workshop.',
          organizer: 'Design Society',
          coordinator: 'Alex Chen',
          schedule: 'Check-in and workshop.',
          participants: 0,
          capacity: 30,
          registrationState: RegistrationState.unavailable,
          paletteIndex: 0,
          venueId: 'venue-001',
          startTime: '2026-12-10T14:00:00',
          endTime: '2026-12-10T16:00:00',
          registrationDeadline: '2026-12-09T23:59:00',
          posterBytes: Uint8List.fromList([1, 2, 3]),
          posterFileName: 'poster.png',
        ),
      );
      expect(created.activity.id, 'activity-001');
      expect(requests, hasLength(2));
    },
  );

  test(
    'activity and participant registration APIs use the agreed contract',
    () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add('${request.method} ${request.url.path}');
        expect(request.headers['Authorization'], 'Bearer campus-token');

        if (request.url.path == '/api/activities') {
          expect(request.url.queryParameters['page'], '1');
          expect(request.url.queryParameters['pageSize'], '20');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'items': [_activity()],
                'page': 1,
                'pageSize': 20,
                'total': 1,
                'totalPages': 1,
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/registrations' &&
            request.method == 'POST') {
          expect(jsonDecode(request.body), {'activityId': 'activity-001'});
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'registration-001',
                'registeredCount': 9,
                'capacity': 30,
              },
            }),
            201,
          );
        }
        if (request.url.path == '/api/activities/activity-001') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': _activity(state: 'REGISTERED'),
            }),
            200,
          );
        }
        if (request.url.path == '/api/registrations/my') {
          expect(request.url.queryParameters['status'], 'REGISTERED');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'items': [
                  {
                    'id': 'registration-001',
                    'status': 'REGISTERED',
                    'registeredAt': '2026-12-04T10:00:00+08:00',
                    'activity': _activity(state: 'REGISTERED'),
                  },
                ],
                'page': 1,
                'pageSize': 20,
                'total': 1,
                'totalPages': 1,
              },
            }),
            200,
          );
        }
        expect(request.method, 'DELETE');
        expect(request.url.path, '/api/registrations/registration-001');
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      });
      final service = ApiCampusService(session: _session, client: client);

      final page = await service.getActivities(page: 1, pageSize: 20);
      expect(page.items.single.title, 'Campus Design Workshop');
      expect(page.items.single.venueId, 'venue-001');

      final registered = await service.registerForActivity('activity-001');
      expect(registered.participants, 9);

      final mine = await service.getMyRegistrations(page: 1, pageSize: 20);
      expect(mine.items.single.id, 'registration-001');
      expect(mine.items.single.activity.registrationState.name, 'registered');

      await service.cancelRegistration('registration-001');
      expect(paths, contains('POST /api/registrations'));
      expect(paths, contains('GET /api/registrations/my'));
    },
  );

  test('reviewer endpoints load queues and submit decisions', () async {
    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer campus-token');
      if (request.url.path == '/api/reviews/pending') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'items': [
                {
                  'id': 'review-001',
                  'submittedAt': '2026-12-04T09:00:00+08:00',
                  'decision': 'PENDING',
                  'hasPoster': true,
                  'hasVenueConflict': false,
                  'activity': _activity(),
                },
              ],
            },
          }),
          200,
        );
      }
      if (request.url.path == '/api/reviews/history') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'items': []},
          }),
          200,
        );
      }
      expect(request.url.path, '/api/reviews/review-001/approve');
      expect(request.method, 'POST');
      expect(jsonDecode(request.body), {'comment': 'Looks good.'});
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'id': 'review-001',
            'submittedAt': '2026-12-04T09:00:00+08:00',
            'decision': 'APPROVED',
            'reviewerComment': 'Looks good.',
            'hasPoster': true,
            'hasVenueConflict': false,
            'activity': _activity(),
          },
        }),
        200,
      );
    });
    final service = ApiCampusService(session: _session, client: client);

    final reviews = await service.getReviews();
    expect(reviews, hasLength(1));
    final approved = await service.approveReview('review-001', 'Looks good.');
    expect(approved.decision.name, 'approved');
  });

  test(
    'organizer APIs load owned activities and participant identities',
    () async {
      final client = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer campus-token');
        if (request.url.path == '/api/activities/my') {
          expect(request.url.queryParameters['pageSize'], '100');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'items': [
                  {
                    ..._activity(state: 'UNAVAILABLE'),
                    'status': 'APPROVED',
                    'registrationState': 'UNAVAILABLE',
                  },
                  {
                    ..._activity(state: 'UNAVAILABLE'),
                    'id': 'activity-cancelled',
                    'title': 'Withdrawn activity',
                    'status': 'CANCELLED',
                    'registrationState': 'UNAVAILABLE',
                  },
                ],
              },
            }),
            200,
          );
        }
        expect(request.url.path, '/api/activities/activity-001/registrations');
        expect(request.url.queryParameters['status'], 'REGISTERED');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'items': [
                {
                  'id': 'registration-001',
                  'participant': {
                    'displayName': 'Student One',
                    'studentId': '2026001001',
                  },
                  'registeredAt': '2026-12-04T10:00:00+08:00',
                },
              ],
            },
          }),
          200,
        );
      });
      final service = ApiCampusService(session: _session, client: client);

      final activities = await service.getOrganizerActivities();
      expect(activities, hasLength(1));
      expect(activities.single.status.name, 'approved');
      expect(activities.single.activity.id, 'activity-001');
      final participants = await service.getActivityParticipants(
        'activity-001',
      );
      expect(participants.single.name, 'Student One');
      expect(participants.single.studentId, '2026001001');
    },
  );

  test('organizer withdrawal uses the activity DELETE endpoint', () async {
    final client = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer campus-token');
      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/activities/activity-pending');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'id': 'activity-pending', 'status': 'CANCELLED'},
        }),
        200,
      );
    });
    final service = ApiCampusService(session: _session, client: client);

    await service.cancelActivity('activity-pending');
  });

  test(
    'club APIs use membership paths and include the selected position',
    () async {
      final paths = <String>[];
      final client = MockClient((request) async {
        paths.add('${request.method} ${request.url.path}');
        expect(request.headers['Authorization'], 'Bearer campus-token');
        if (request.url.path == '/api/clubs') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': [
                {
                  'id': 'club-001',
                  'clubName': 'Design Society',
                  'category': 'Arts',
                  'description': 'Design together.',
                  'advisorName': 'Professor Lee',
                  'capacity': 50,
                  'memberCount': 12,
                  'myMembershipStatus': null,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/memberships/my') {
          expect(request.url.queryParameters['status'], 'APPROVED');
          expect(request.url.queryParameters['page'], '1');
          expect(request.url.queryParameters['pageSize'], '20');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'items': [
                  {
                    'id': 'membership-approved-001',
                    'status': 'APPROVED',
                    'position': 'CLUB_MEMBER',
                    'club': {
                      'id': 'club-001',
                      'clubName': 'Design Society',
                      'category': 'Arts',
                      'description': 'Design together.',
                      'advisorName': 'Professor Lee',
                      'capacity': 50,
                      'memberCount': 12,
                    },
                  },
                ],
                'page': 1,
                'pageSize': 20,
                'total': 1,
                'totalPages': 1,
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/memberships') {
          expect(jsonDecode(request.body), {
            'clubId': 'club-001',
            'position': 'DEPARTMENT_MANAGER',
          });
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'membership-001',
                'clubId': 'club-001',
                'status': 'PENDING',
                'position': 'DEPARTMENT_MANAGER',
              },
            }),
            201,
          );
        }
        if (request.url.path ==
            '/api/clubs/my/members/membership-001/approve') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'id': 'membership-001',
                'participant': {
                  'displayName': 'Student One',
                  'studentId': '2026001001',
                },
                'position': 'DEPARTMENT_MANAGER',
                'status': 'APPROVED',
              },
            }),
            200,
          );
        }
        fail('Unexpected request: ${request.method} ${request.url}');
      });
      final service = ApiCampusService(session: _session, client: client);

      final clubs = await service.getClubs();
      expect(clubs.single.advisor, 'Professor Lee');
      final myClubs = await service.getMyClubs();
      expect(myClubs.single.name, 'Design Society');
      expect(myClubs.single.applicationState, ClubApplicationState.joined);
      expect(myClubs.single.requestedPosition, ClubPosition.member);
      final application = await service.applyToClub(
        'club-001',
        ClubPosition.departmentManager,
      );
      expect(application.applicationState.name, 'pending');
      final member = await service.approveClubRequest('membership-001');
      expect(member.id, 'membership-001');
      expect(member.position, ClubPosition.departmentManager);
      expect(paths, contains('POST /api/memberships'));
      expect(paths, contains('GET /api/memberships/my'));
    },
  );

  test(
    'club recruitment update keeps the backend club name read-only',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/clubs/my/recruitment');
        expect(request.method, 'PUT');
        expect(request.headers['Authorization'], 'Bearer campus-token');
        expect(request.body, isNot(contains('name="clubName"')));
        expect(request.body, contains('name="description"'));
        expect(request.body, contains('name="advisorName"'));
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 'club-001',
              'clubName': 'Design Society',
              'category': 'Arts',
              'description': 'Updated recruitment information.',
              'advisorName': 'Professor Lee',
              'capacity': 50,
              'memberCount': 12,
            },
          }),
          200,
        );
      });
      final service = ApiCampusService(session: _session, client: client);
      final updated = await service.updateClubRecruitment(
        const ClubRecruitment(
          id: 'club-001',
          name: 'A client-side name that must not be submitted',
          category: 'Arts',
          description: 'Updated recruitment information.',
          advisor: 'Professor Lee',
          members: 12,
          capacity: 50,
          paletteIndex: 0,
        ),
      );
      expect(updated.name, 'Design Society');
    },
  );

  test('nested backend errors are shown to the user', () async {
    final service = ApiCampusService(
      session: _session,
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {
              'code': 'APPLICATION_PENDING',
              'message': 'A pending application already exists.',
            },
          }),
          409,
        );
      }),
    );

    expect(
      () => service.getClubs(),
      throwsA(
        isA<CampusServiceException>().having(
          (error) => error.userMessage,
          'message',
          'A pending application already exists.',
        ),
      ),
    );
  });
}
