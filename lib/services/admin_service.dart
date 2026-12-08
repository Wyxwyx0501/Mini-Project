import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/admin_user.dart';
import '../models/user_role.dart';

abstract interface class AdminService {
  Future<List<AdminUserAccount>> getUsers();

  Future<AdminUserAccount> createUser(AdminUserInput input);

  Future<AdminUserAccount> updateUser(String userId, AdminUserInput input);

  Future<void> setUserActive(String userId, bool isActive);

  Future<void> deleteUser(String userId);

  void close();
}

class AdminServiceException implements Exception {
  const AdminServiceException(this.userMessage);

  final String userMessage;

  @override
  String toString() => userMessage;
}

class ApiAdminService implements AdminService {
  ApiAdminService({required this.session, http.Client? client})
    : _client = client ?? http.Client();

  static const _requestTimeout = Duration(seconds: 10);

  final AuthSession session;
  final http.Client _client;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json; charset=UTF-8',
    'Authorization': 'Bearer ${session.token}',
  };

  @override
  Future<List<AdminUserAccount>> getUsers() async {
    final uri = ApiConfig.endpoint('/api/admin/users')
        .replace(queryParameters: const {'page': '1', 'pageSize': '100'});
    final response = await _send(() => _client.get(uri, headers: _headers));
    final data = _successData(response);
    final rawItems = switch (data) {
      List<dynamic> items => items,
      Map<String, dynamic> map when map['items'] is List<dynamic> =>
        map['items'] as List<dynamic>,
      _ => throw const AdminServiceException(
        'The user list response has an unexpected format.',
      ),
    };
    return rawItems.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const AdminServiceException(
          'The user list contains invalid account data.',
        );
      }
      return _accountFromJson(item);
    }).toList();
  }

  @override
  Future<AdminUserAccount> createUser(AdminUserInput input) async {
    final response = await _send(
      () => _client.post(
        ApiConfig.endpoint('/api/admin/users'),
        headers: _headers,
        body: jsonEncode(input.toJson()),
      ),
    );
    final data = _successData(response);
    final parsed = _tryAccountFromData(data);
    if (parsed != null) return parsed;
    final users = await getUsers();
    return users.firstWhere(
      (user) => user.username == input.username,
      orElse: () => throw const AdminServiceException(
        'The account was submitted, but the server did not return the created account.',
      ),
    );
  }

  @override
  Future<AdminUserAccount> updateUser(
    String userId,
    AdminUserInput input,
  ) async {
    final response = await _send(
      () => _client.put(
        ApiConfig.endpoint('/api/admin/users/$userId'),
        headers: _headers,
        body: jsonEncode(input.toJson()),
      ),
    );
    final data = _successData(response);
    final parsed = _tryAccountFromData(data);
    if (parsed != null) return parsed;
    final users = await getUsers();
    return users.firstWhere(
      (user) => user.id == userId,
      orElse: () => throw const AdminServiceException(
        'The changes were submitted, but the server did not return the updated account.',
      ),
    );
  }

  @override
  Future<void> setUserActive(String userId, bool isActive) async {
    final response = await _send(
      () => _client.patch(
        ApiConfig.endpoint('/api/admin/users/$userId/status'),
        headers: _headers,
        body: jsonEncode({'isActive': isActive}),
      ),
    );
    _ensureSuccess(response);
  }

  @override
  Future<void> deleteUser(String userId) async {
    final response = await _send(
      () => _client.delete(
        ApiConfig.endpoint('/api/admin/users/$userId'),
        headers: _headers,
      ),
    );
    _ensureSuccess(response);
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_requestTimeout);
    } on TimeoutException {
      throw const AdminServiceException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const AdminServiceException(
        'Unable to connect to the server. Please check the API address and CORS settings.',
      );
    }
  }

  dynamic _successData(http.Response response) {
    _ensureSuccess(response);
    if (response.bodyBytes.isEmpty) return null;
    final body = _decodeObject(response);
    if (body['success'] == false) {
      throw AdminServiceException(_errorMessage(body));
    }
    return body.containsKey('data') ? body['data'] : body;
  }

  void _ensureSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    if (response.bodyBytes.isNotEmpty) {
      try {
        final body = _decodeObject(response);
        throw AdminServiceException(_errorMessage(body));
      } on FormatException {
        // Fall through to the status-code message.
      }
    }
    throw AdminServiceException(
      'The server returned an unexpected response (${response.statusCode}).',
    );
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
    throw const FormatException('Expected a JSON object.');
  }

  String _errorMessage(Map<String, dynamic> body) {
    if (body['message'] is String) return body['message'] as String;
    final error = body['error'];
    if (error is Map<String, dynamic> && error['message'] is String) {
      return error['message'] as String;
    }
    if (error is String && error.isNotEmpty) return error;
    return 'The account operation could not be completed.';
  }

  AdminUserAccount? _tryAccountFromData(dynamic data) {
    if (data is! Map<String, dynamic>) return null;
    final value = data['user'] ?? data['account'] ?? data;
    if (value is! Map<String, dynamic>) return null;
    try {
      return _accountFromJson(value);
    } on AdminServiceException {
      return null;
    }
  }

  AdminUserAccount _accountFromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final username = json['username'];
    final role = json['role'];
    if (id is! String || username is! String || role is! String) {
      throw const AdminServiceException(
        'The server returned incomplete account information.',
      );
    }

    final UserRole parsedRole;
    try {
      parsedRole = userRoleFromApiValue(role);
    } on FormatException {
      throw const AdminServiceException(
        'The server returned an unsupported account role.',
      );
    }

    return AdminUserAccount(
      id: id,
      username: username,
      displayName: (json['displayName'] as String?) ?? username,
      role: parsedRole,
      isActive: json['isActive'] != false,
      clubName: json['clubName'] as String?,
      studentId: json['studentId'] as String?,
      createdAt: _dateTimeOrNull(json['createdAt']),
      updatedAt: _dateTimeOrNull(json['updatedAt']),
    );
  }

  DateTime? _dateTimeOrNull(dynamic value) {
    return value is String ? DateTime.tryParse(value) : null;
  }

  @override
  void close() => _client.close();
}

class MockAdminService implements AdminService {
  final List<AdminUserAccount> _users = [
    const AdminUserAccount(
      id: 'participant-001',
      username: 'participant',
      displayName: 'Jamie Lee',
      studentId: '2026001001',
      role: UserRole.participant,
      isActive: true,
    ),
    const AdminUserAccount(
      id: 'participant-002',
      username: 'alex.wang',
      displayName: 'Alex Wang',
      studentId: '2026001028',
      role: UserRole.participant,
      isActive: false,
    ),
    const AdminUserAccount(
      id: 'organizer-001',
      username: 'organizer',
      displayName: 'Design Society',
      clubName: 'Design Society',
      role: UserRole.organizer,
      isActive: true,
    ),
    const AdminUserAccount(
      id: 'organizer-002',
      username: 'robotics.club',
      displayName: 'Robotics Society',
      clubName: 'Robotics Society',
      role: UserRole.organizer,
      isActive: true,
    ),
    const AdminUserAccount(
      id: 'reviewer-001',
      username: 'reviewer',
      displayName: 'Campus Reviewer',
      role: UserRole.reviewer,
      isActive: true,
    ),
    const AdminUserAccount(
      id: 'admin-001',
      username: 'administrator',
      displayName: 'System Administrator',
      role: UserRole.administrator,
      isActive: true,
    ),
  ];

  @override
  Future<List<AdminUserAccount>> getUsers() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return List<AdminUserAccount>.from(_users);
  }

  @override
  Future<AdminUserAccount> createUser(AdminUserInput input) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (_users.any((user) => user.username == input.username)) {
      throw const AdminServiceException('This username is already in use.');
    }
    if (input.role == UserRole.organizer &&
        _users.any(
          (user) =>
              user.role == UserRole.organizer &&
              user.clubName?.trim().toLowerCase() ==
                  input.clubName?.trim().toLowerCase(),
        )) {
      throw const AdminServiceException(
        'This club already has an organizer account.',
      );
    }
    final account = AdminUserAccount(
      id: 'mock-${DateTime.now().millisecondsSinceEpoch}',
      username: input.username,
      displayName: input.displayName,
      role: input.role,
      isActive: true,
      clubName: input.clubName,
      studentId: input.studentId,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    _users.add(account);
    return account;
  }

  @override
  Future<AdminUserAccount> updateUser(
    String userId,
    AdminUserInput input,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final index = _users.indexWhere((user) => user.id == userId);
    if (index == -1) {
      throw const AdminServiceException('The account could not be found.');
    }
    final current = _users[index];
    if (current.role == UserRole.organizer &&
        (input.role != UserRole.organizer ||
            input.clubName?.trim() != current.clubName?.trim())) {
      throw const AdminServiceException(
        "The organizer's club assignment cannot be changed here.",
      );
    }
    if (input.role == UserRole.organizer &&
        _users.any(
          (user) =>
              user.id != userId &&
              user.role == UserRole.organizer &&
              user.clubName?.trim().toLowerCase() ==
                  input.clubName?.trim().toLowerCase(),
        )) {
      throw const AdminServiceException(
        'This club already has an organizer account.',
      );
    }
    final updated = AdminUserAccount(
      id: current.id,
      username: input.username,
      displayName: input.displayName,
      role: input.role,
      isActive: current.isActive,
      clubName: input.clubName,
      studentId: input.studentId,
      createdAt: current.createdAt,
      updatedAt: DateTime.now(),
    );
    _users[index] = updated;
    return updated;
  }

  @override
  Future<void> setUserActive(String userId, bool isActive) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    final index = _users.indexWhere((user) => user.id == userId);
    if (index == -1) {
      throw const AdminServiceException('The account could not be found.');
    }
    _users[index] = _users[index].copyWith(isActive: isActive);
  }

  @override
  Future<void> deleteUser(String userId) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    _users.removeWhere((user) => user.id == userId);
  }

  @override
  void close() {}
}
