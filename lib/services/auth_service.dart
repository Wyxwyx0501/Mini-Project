import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/user_role.dart';

abstract interface class AuthService {
  Future<AuthSession?> signIn({
    required String username,
    required String password,
    required UserRole expectedRole,
  });

  Future<void> signOut(AuthSession session);

  void close();
}

class AuthServiceException implements Exception {
  const AuthServiceException(this.userMessage);

  final String userMessage;

  @override
  String toString() => userMessage;
}

class ApiAuthService implements AuthService {
  ApiAuthService({http.Client? client}) : _client = client ?? http.Client();

  static const _requestTimeout = Duration(seconds: 10);

  final http.Client _client;

  @override
  Future<AuthSession?> signIn({
    required String username,
    required String password,
    required UserRole expectedRole,
  }) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            ApiConfig.endpoint('/api/login'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: jsonEncode({
              'username': username.trim(),
              'password': password,
            }),
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw const AuthServiceException(
        'The server took too long to respond. Please try again.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'Unable to connect to the server. Please check the API address and CORS settings.',
      );
    }

    if (response.statusCode == 400 ||
        response.statusCode == 401 ||
        response.statusCode == 403) {
      return null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthServiceException(
        'The server returned an unexpected response (${response.statusCode}).',
      );
    }

    final body = _decodeObject(response);
    if (body['success'] != true) return null;

    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const AuthServiceException(
        'The login response does not contain valid session data.',
      );
    }
    final token = data['token'];
    final user = data['user'];
    if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
      throw const AuthServiceException(
        'The login response is missing the token or user information.',
      );
    }

    final userId = user['id'];
    final returnedUsername = user['username'];
    final roleValue = user['role'];
    if (userId is! String ||
        returnedUsername is! String ||
        roleValue is! String) {
      throw const AuthServiceException(
        'The login response contains invalid user information.',
      );
    }
    if (user['isActive'] == false) return null;

    final UserRole actualRole;
    try {
      actualRole = userRoleFromApiValue(roleValue);
    } on FormatException {
      throw const AuthServiceException(
        'The server returned an unsupported account role.',
      );
    }

    final session = AuthSession(
      userId: userId,
      username: returnedUsername,
      role: actualRole,
      token: token,
    );

    if (actualRole != expectedRole) {
      try {
        await signOut(session);
      } on AuthServiceException {
        // The role still does not match. The frontend must not keep this token.
      }
      return null;
    }

    return session;
  }

  @override
  Future<void> signOut(AuthSession session) async {
    if (session.token.isEmpty) return;

    final http.Response response;
    try {
      response = await _client
          .post(
            ApiConfig.endpoint('/api/logout'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=UTF-8',
              'Authorization': 'Bearer ${session.token}',
            },
          )
          .timeout(_requestTimeout);
    } on TimeoutException {
      throw const AuthServiceException(
        'The logout request timed out. You have been signed out locally.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'The server could not confirm logout. You have been signed out locally.',
      );
    }

    // An expired or already invalid token is already effectively signed out.
    if (response.statusCode == 401) return;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthServiceException(
        'The server could not confirm logout (${response.statusCode}). You have been signed out locally.',
      );
    }
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // Converted to a user-facing integration error below.
    }
    throw const AuthServiceException('The server response is not valid JSON.');
  }

  @override
  void close() => _client.close();
}
