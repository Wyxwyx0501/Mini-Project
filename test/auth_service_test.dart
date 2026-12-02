import 'dart:convert';

import 'package:campus_activities/models/user_role.dart';
import 'package:campus_activities/services/auth_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('login parses the session and logout sends the bearer token', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/login') {
        expect(request.method, 'POST');
        expect(request.headers['Content-Type'], contains('application/json'));
        expect(jsonDecode(request.body), {
          'username': 'reviewer',
          'password': 'secret',
        });
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'test-access-token',
              'user': {
                'id': 'user003',
                'username': 'reviewer',
                'role': 'REVIEWER',
                'isActive': true,
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }

      expect(request.url.path, '/api/logout');
      expect(request.method, 'POST');
      expect(request.headers['Authorization'], 'Bearer test-access-token');
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'message': 'Logged out successfully'},
        }),
        200,
      );
    });
    final service = ApiAuthService(client: client);

    final session = await service.signIn(
      username: 'reviewer',
      password: 'secret',
      expectedRole: UserRole.reviewer,
    );

    expect(session, isNotNull);
    expect(session!.userId, 'user003');
    expect(session.role, UserRole.reviewer);
    expect(session.token, 'test-access-token');

    await service.signOut(session);
    expect(requests, hasLength(2));
  });

  test(
    'a role mismatch returns no session and invalidates the token',
    () async {
      var logoutCalled = false;
      final client = MockClient((request) async {
        if (request.url.path == '/api/logout') {
          logoutCalled = true;
          expect(request.headers['Authorization'], 'Bearer wrong-role-token');
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'wrong-role-token',
              'user': {
                'id': 'user002',
                'username': 'organizer',
                'role': 'ORGANIZER',
                'isActive': true,
              },
            },
          }),
          200,
        );
      });
      final service = ApiAuthService(client: client);

      final session = await service.signIn(
        username: 'organizer',
        password: 'secret',
        expectedRole: UserRole.participant,
      );

      expect(session, isNull);
      expect(logoutCalled, isTrue);
    },
  );
}
