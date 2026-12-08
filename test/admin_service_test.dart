import 'dart:convert';

import 'package:campus_activities/models/admin_user.dart';
import 'package:campus_activities/models/user_role.dart';
import 'package:campus_activities/services/admin_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('administrator service sends bearer auth and parses accounts', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      expect(request.headers['Authorization'], 'Bearer admin-token');

      if (request.method == 'GET') {
        expect(request.url.path, '/api/admin/users');
        expect(request.url.queryParameters['pageSize'], '100');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'items': [
                {
                  'id': 'participant-001',
                  'username': 'student.one',
                  'displayName': 'Student One',
                  'role': 'PARTICIPANT',
                  'studentId': '2026001001',
                  'isActive': true,
                },
              ],
            },
          }),
          200,
        );
      }

      if (request.method == 'POST') {
        expect(request.url.path, '/api/admin/users');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['role'], 'ORGANIZER');
        expect(body['clubName'], 'Design Society');
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'id': 'organizer-002',
              'username': body['username'],
              'displayName': body['displayName'],
              'role': body['role'],
              'clubName': body['clubName'],
              'isActive': true,
            },
          }),
          201,
        );
      }

      if (request.method == 'PATCH') {
        expect(request.url.path, '/api/admin/users/organizer-002/status');
        expect(jsonDecode(request.body), {'isActive': false});
        return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
      }

      expect(request.method, 'DELETE');
      expect(request.url.path, '/api/admin/users/organizer-002');
      return http.Response(jsonEncode({'success': true, 'data': {}}), 200);
    });
    final service = ApiAdminService(
      session: const AuthSession(
        userId: 'admin-001',
        username: 'administrator',
        role: UserRole.administrator,
        token: 'admin-token',
      ),
      client: client,
    );

    final users = await service.getUsers();
    expect(users, hasLength(1));
    expect(users.single.displayName, 'Student One');
    expect(users.single.studentId, '2026001001');

    final created = await service.createUser(
      const AdminUserInput(
        username: 'design.club',
        displayName: 'Design Society',
        password: 'temporary123',
        role: UserRole.organizer,
        clubName: 'Design Society',
      ),
    );
    expect(created.role, UserRole.organizer);

    await service.setUserActive(created.id, false);
    await service.deleteUser(created.id);
    expect(requests, hasLength(4));
  });

  test('duplicate organizer club error is shown from the backend', () async {
    final service = ApiAdminService(
      session: const AuthSession(
        userId: 'admin-001',
        username: 'administrator',
        role: UserRole.administrator,
        token: 'admin-token',
      ),
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/admin/users');
        return http.Response(
          jsonEncode({
            'success': false,
            'error': {
              'code': 'CLUB_NAME_EXISTS',
              'message': 'This club already has an organizer account.',
            },
          }),
          409,
        );
      }),
    );

    expect(
      () => service.createUser(
        const AdminUserInput(
          username: 'duplicate.club',
          displayName: 'Duplicate Club Organizer',
          password: 'temporary123',
          role: UserRole.organizer,
          clubName: 'Design Society',
        ),
      ),
      throwsA(
        isA<AdminServiceException>().having(
          (error) => error.userMessage,
          'message',
          'This club already has an organizer account.',
        ),
      ),
    );
  });
}
