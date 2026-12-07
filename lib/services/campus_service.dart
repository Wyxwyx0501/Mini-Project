import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../config/api_config.dart';
import '../data/mock_data.dart';
import '../models/activity.dart';
import '../models/club.dart';
import '../models/organizer_activity.dart';
import '../models/review_record.dart';
import '../models/user_role.dart';

class PageResult<T> {
  const PageResult({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
  final int totalPages;
}

class VenueOption {
  const VenueOption({required this.id, required this.name});

  final String id;
  final String name;
}

class CampusServiceException implements Exception {
  const CampusServiceException(this.userMessage, {this.statusCode});

  final String userMessage;
  final int? statusCode;

  @override
  String toString() => userMessage;
}

class ActivityPosterUploadException extends CampusServiceException {
  const ActivityPosterUploadException(
    super.userMessage, {
    required this.activityId,
    super.statusCode,
  });

  final String activityId;
}

abstract interface class CampusService {
  Future<PageResult<Activity>> getActivities({
    required int page,
    required int pageSize,
    String search,
  });

  Future<List<Activity>> getFeaturedActivities({int limit});

  Future<Activity> getActivity(String activityId);

  Future<Activity> registerForActivity(String activityId);

  Future<List<String>> getActivityCategories();

  Future<List<VenueOption>> getVenues();

  Future<PageResult<ActivityRegistration>> getMyRegistrations({
    required int page,
    required int pageSize,
  });

  Future<void> cancelRegistration(String registrationId);

  Future<List<OrganizerActivityRecord>> getOrganizerActivities();

  Future<OrganizerActivityRecord> getOrganizerActivity(String activityId);

  Future<OrganizerActivityRecord> createActivity(Activity activity);

  Future<OrganizerActivityRecord> updateActivity(Activity activity);

  Future<void> cancelActivity(String activityId);

  Future<List<ParticipantEntry>> getActivityParticipants(String activityId);

  Future<List<ReviewRecord>> getReviews();

  Future<ReviewRecord> getReview(String reviewId);

  Future<ReviewRecord> approveReview(String reviewId, String comment);

  Future<ReviewRecord> rejectReview(String reviewId, String comment);

  Future<List<ClubRecruitment>> getClubs({String search});

  Future<List<ClubRecruitment>> getMyClubs();

  Future<ClubRecruitment> applyToClub(String clubId, ClubPosition position);

  Future<OrganizerClubData> getOrganizerClub();

  Future<ClubRecruitment> updateClubRecruitment(ClubRecruitment club);

  Future<ClubMember> approveClubRequest(String requestId);

  Future<void> rejectClubRequest(String requestId);

  Future<ClubMember> changeClubMemberPosition(
    String membershipId,
    ClubPosition position,
  );

  Future<void> removeClubMember(String membershipId);

  Future<void> reportAccountIssue({
    required String category,
    required String description,
  });

  void close();
}

class ApiCampusService implements CampusService {
  ApiCampusService({required this.session, http.Client? client})
    : _client = client ?? http.Client();

  final AuthSession session;
  final http.Client _client;

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer ${session.token}',
  };

  @override
  Future<PageResult<Activity>> getActivities({
    required int page,
    required int pageSize,
    String search = '',
  }) async {
    final uri = ApiConfig.endpoint('/api/activities').replace(
      queryParameters: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    final data = await _get(uri);
    return _page(data, _activityFromJson, page: page, pageSize: pageSize);
  }

  @override
  Future<List<Activity>> getFeaturedActivities({int limit = 5}) async {
    final uri = ApiConfig.endpoint('/api/activities/featured')
        .replace(queryParameters: {'limit': '$limit'});
    final data = await _get(uri);
    return _items(data).map(_activityFromJson).toList();
  }

  @override
  Future<Activity> getActivity(String activityId) async {
    final data = await _get(ApiConfig.endpoint('/api/activities/$activityId'));
    return _activityFromJson(_object(data));
  }

  @override
  Future<Activity> registerForActivity(String activityId) async {
    final data = await _post(ApiConfig.endpoint('/api/registrations'), {
      'activityId': activityId,
    });
    final object = _object(data);
    final registeredCount = _integer(object['registeredCount']);
    final capacity = _integer(object['capacity']);
    final current = await getActivity(activityId);
    return current.copyWith(
      participants: registeredCount ?? current.participants,
      capacity: capacity ?? current.capacity,
      registrationState: RegistrationState.registered,
    );
  }

  @override
  Future<List<String>> getActivityCategories() async {
    final data = await _get(ApiConfig.endpoint('/api/activity-categories'));
    final source = data is Map<String, dynamic> ? data['items'] : data;
    if (source is! List) return const [];
    return source
        .map((item) {
          if (item is Map) {
            return _string(item['name'] ?? item['category'] ?? item['value']);
          }
          return _string(item);
        })
        .where((item) => item.isNotEmpty)
        .toList();
  }

  @override
  Future<List<VenueOption>> getVenues() async {
    final uri = ApiConfig.endpoint('/api/venues')
        .replace(queryParameters: {'isActive': 'true'});
    final data = await _get(uri);
    return _items(data).map((item) {
      return VenueOption(
        id: _string(item['id'] ?? item['venueId']),
        name: _string(
          item['name'] ?? item['location'] ?? item['displayName'],
          fallback: 'Campus venue',
        ),
      );
    }).toList();
  }

  @override
  Future<PageResult<ActivityRegistration>> getMyRegistrations({
    required int page,
    required int pageSize,
  }) async {
    final uri = ApiConfig.endpoint('/api/registrations/my').replace(
      queryParameters: {
        'page': '$page',
        'pageSize': '$pageSize',
        'status': 'REGISTERED',
      },
    );
    final data = await _get(uri);
    return _page(data, _registrationFromJson, page: page, pageSize: pageSize);
  }

  @override
  Future<void> cancelRegistration(String registrationId) async {
    await _delete(ApiConfig.endpoint('/api/registrations/$registrationId'));
  }

  @override
  Future<List<OrganizerActivityRecord>> getOrganizerActivities() async {
    final uri = ApiConfig.endpoint('/api/activities/my')
        .replace(queryParameters: {'page': '1', 'pageSize': '100'});
    final data = await _get(uri);
    return _items(data).map(_organizerRecordFromJson).toList();
  }

  @override
  Future<OrganizerActivityRecord> getOrganizerActivity(
    String activityId,
  ) async {
    final data = await _get(ApiConfig.endpoint('/api/activities/$activityId'));
    return _organizerRecordFromJson(_object(data));
  }

  @override
  Future<OrganizerActivityRecord> createActivity(Activity activity) async {
    final data = await _sendActivityDetails(
      'POST',
      '/api/activities',
      activity,
    );
    var object = _object(data);
    final activityId = _string(object['id'] ?? object['activityId']);
    if (activityId.isEmpty) {
      throw const CampusServiceException(
        'The server created the activity but did not return its ID.',
      );
    }
    if (activity.posterBytes != null) {
      try {
        final uploaded = await _uploadActivityPoster(activityId, activity);
        if (uploaded != null) object = uploaded;
      } on CampusServiceException catch (error) {
        throw ActivityPosterUploadException(
          'The activity was submitted, but the poster upload failed. ${error.userMessage}',
          activityId: activityId,
          statusCode: error.statusCode,
        );
      }
    }
    if (!object.containsKey('title')) {
      return getOrganizerActivity(activityId);
    }
    return _organizerRecordFromJson(object);
  }

  @override
  Future<OrganizerActivityRecord> updateActivity(Activity activity) async {
    final data = await _sendActivityDetails(
      'PUT',
      '/api/activities/${activity.id}',
      activity,
    );
    var object = _object(data);
    if (activity.posterBytes != null) {
      final uploaded = await _uploadActivityPoster(activity.id, activity);
      if (uploaded != null) object = uploaded;
    }
    if (!object.containsKey('title')) {
      return getOrganizerActivity(activity.id);
    }
    return _organizerRecordFromJson(object);
  }

  @override
  Future<void> cancelActivity(String activityId) async {
    await _delete(ApiConfig.endpoint('/api/activities/$activityId'));
  }

  @override
  Future<List<ParticipantEntry>> getActivityParticipants(
    String activityId,
  ) async {
    final uri = ApiConfig.endpoint('/api/activities/$activityId/registrations')
        .replace(
          queryParameters: {
            'page': '1',
            'pageSize': '100',
            'status': 'REGISTERED',
          },
        );
    final data = await _get(uri);
    return _items(data).map((json) {
      final participant = _object(json['participant']);
      return ParticipantEntry(
        name: _string(participant['displayName'], fallback: 'Unknown student'),
        studentId: _string(participant['studentId'], fallback: '—'),
        registeredAt: _formatDateTime(_string(json['registeredAt'])),
      );
    }).toList();
  }

  @override
  Future<List<ReviewRecord>> getReviews() async {
    final pendingUri = ApiConfig.endpoint('/api/reviews/pending')
        .replace(queryParameters: {'page': '1', 'pageSize': '100'});
    final historyUri = ApiConfig.endpoint('/api/reviews/history')
        .replace(queryParameters: {'page': '1', 'pageSize': '100'});
    final results = await Future.wait([_get(pendingUri), _get(historyUri)]);
    return [
      ..._items(results[0]).map(_reviewFromJson),
      ..._items(results[1]).map(_reviewFromJson),
    ];
  }

  @override
  Future<ReviewRecord> getReview(String reviewId) => _getReview(reviewId);

  @override
  Future<ReviewRecord> approveReview(String reviewId, String comment) async {
    final data = await _post(
      ApiConfig.endpoint('/api/reviews/$reviewId/approve'),
      {'comment': comment},
    );
    final object = _object(data);
    if (object.containsKey('activity')) return _reviewFromJson(object);
    return (await _getReview(reviewId))
        .copyWith(decision: ReviewDecision.approved, reviewerComment: comment);
  }

  @override
  Future<ReviewRecord> rejectReview(String reviewId, String comment) async {
    final data = await _post(
      ApiConfig.endpoint('/api/reviews/$reviewId/reject'),
      {'comment': comment},
    );
    final object = _object(data);
    if (object.containsKey('activity')) return _reviewFromJson(object);
    return (await _getReview(reviewId))
        .copyWith(decision: ReviewDecision.rejected, reviewerComment: comment);
  }

  Future<ReviewRecord> _getReview(String reviewId) async {
    final data = await _get(ApiConfig.endpoint('/api/reviews/$reviewId'));
    return _reviewFromJson(_object(data));
  }

  @override
  Future<List<ClubRecruitment>> getClubs({String search = ''}) async {
    final data = await _get(ApiConfig.endpoint('/api/clubs'));
    final clubs = _items(data).map(_clubFromJson).toList();
    final query = search.trim().toLowerCase();
    if (query.isEmpty) return clubs;
    return clubs.where((club) {
      return club.name.toLowerCase().contains(query) ||
          club.category.toLowerCase().contains(query) ||
          club.advisor.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Future<List<ClubRecruitment>> getMyClubs() async {
    final uri = ApiConfig.endpoint('/api/memberships/my').replace(
      queryParameters: {'status': 'APPROVED', 'page': '1', 'pageSize': '20'},
    );
    final data = await _get(uri);
    return _items(data).map((membership) {
      final clubJson = _object(membership['club']);
      final club = _clubFromJson(clubJson.isEmpty ? membership : clubJson);
      final position = _nullableString(
        membership['position'] ?? membership['myRequestedPosition'],
      );
      return club.copyWith(
        applicationState: ClubApplicationState.joined,
        requestedPosition: position == null ? null : _position(position),
      );
    }).toList();
  }

  @override
  Future<ClubRecruitment> applyToClub(
    String clubId,
    ClubPosition position,
  ) async {
    final data = await _post(ApiConfig.endpoint('/api/memberships'), {
      'clubId': clubId,
      'position': position.apiValue,
    });
    final object = _object(data);
    if (object.containsKey('club')) {
      return _clubFromJson(_object(object['club'])).copyWith(
        applicationState: ClubApplicationState.pending,
        requestedPosition: position,
      );
    }
    final clubs = await getClubs();
    final club = clubs.firstWhere((item) => item.id == clubId);
    return club.copyWith(
      applicationState: ClubApplicationState.pending,
      requestedPosition: position,
    );
  }

  @override
  Future<OrganizerClubData> getOrganizerClub() async {
    final data = await _get(ApiConfig.endpoint('/api/clubs/my'));
    final object = _object(data);
    final clubJson = object.containsKey('club')
        ? _object(object['club'])
        : object;
    final club = _clubFromJson(clubJson);
    final results = await Future.wait([
      _optionalClubMembers('APPROVED'),
      _optionalClubMembers('PENDING'),
    ]);
    return OrganizerClubData(
      club: club,
      members: _items(results[0]).map(_clubMemberFromJson).toList(),
      requests: _items(results[1]).map(_clubRequestFromJson).toList(),
    );
  }

  @override
  Future<ClubRecruitment> updateClubRecruitment(ClubRecruitment club) async {
    final request = http.MultipartRequest(
      'PUT',
      ApiConfig.endpoint('/api/clubs/my/recruitment'),
    );
    request.headers.addAll({
      'Accept': 'application/json',
      'Authorization': 'Bearer ${session.token}',
    });
    request.fields.addAll({
      'clubName': club.name,
      'description': club.description,
      'category': club.category,
      'advisorName': club.advisor,
      'capacity': '${club.capacity}',
      'hasPoster':
          '${club.posterBytes != null || (club.posterUrl ?? '').isNotEmpty}',
    });
    if (club.posterBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'poster',
          club.posterBytes!,
          filename: club.posterFileName ?? 'club-poster.jpg',
          contentType: _posterMediaType(club.posterFileName),
        ),
      );
    }
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 15));
    final data = _data(await http.Response.fromStream(streamed));
    return _clubFromJson(_object(data));
  }

  @override
  Future<ClubMember> approveClubRequest(String requestId) async {
    final data = await _post(
      ApiConfig.endpoint('/api/clubs/my/members/$requestId/approve'),
      const {},
    );
    final object = _object(data);
    return _clubMemberFromJson(
      object.containsKey('member') ? _object(object['member']) : object,
    );
  }

  @override
  Future<void> rejectClubRequest(String requestId) async {
    await _post(
      ApiConfig.endpoint('/api/clubs/my/members/$requestId/reject'),
      const {},
    );
  }

  @override
  Future<ClubMember> changeClubMemberPosition(
    String membershipId,
    ClubPosition position,
  ) async {
    final data = await _patch(
      ApiConfig.endpoint('/api/clubs/my/members/$membershipId/position'),
      {'position': position.apiValue},
    );
    return _clubMemberFromJson(_object(data));
  }

  @override
  Future<void> removeClubMember(String membershipId) async {
    await _delete(ApiConfig.endpoint('/api/clubs/my/members/$membershipId'));
  }

  @override
  Future<void> reportAccountIssue({
    required String category,
    required String description,
  }) async {
    await _post(ApiConfig.endpoint('/api/account-issues'), {
      'category': category,
      'description': description,
    });
  }

  Future<dynamic> _sendActivityDetails(
    String method,
    String path,
    Activity activity,
  ) async {
    final body = <String, dynamic>{
      'title': activity.title,
      'description': activity.description,
      'category': activity.category,
      'venueId': activity.venueId,
      'coordinatorName': activity.coordinator,
      'schedule': activity.schedule,
      'startTime': _isoDateTime(activity.startTime ?? activity.time),
      'endTime': _isoDateTime(activity.endTime ?? activity.time),
      'registrationDeadline': _isoDateTime(
        activity.registrationDeadline ?? activity.startTime ?? activity.time,
      ),
      'capacity': activity.capacity,
    };
    final uri = ApiConfig.endpoint(path);
    return method == 'POST' ? _post(uri, body) : _put(uri, body);
  }

  Future<Map<String, dynamic>?> _uploadActivityPoster(
    String activityId,
    Activity activity,
  ) async {
    final request = http.MultipartRequest(
      'POST',
      ApiConfig.endpoint('/api/activities/$activityId/poster'),
    );
    request.headers.addAll({
      'Accept': 'application/json',
      'Authorization': 'Bearer ${session.token}',
    });
    request.files.add(
      http.MultipartFile.fromBytes(
        'poster',
        activity.posterBytes!,
        filename: activity.posterFileName ?? 'poster.jpg',
        contentType: _posterMediaType(activity.posterFileName),
      ),
    );
    try {
      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 15));
      final data = _data(await http.Response.fromStream(streamed));
      final object = _object(data);
      return object.isEmpty ? null : object;
    } on CampusServiceException {
      rethrow;
    } catch (_) {
      throw const CampusServiceException(
        'The activity was saved, but the poster upload could not reach the server.',
      );
    }
  }

  Future<dynamic> _get(Uri uri) =>
      _send(() => _client.get(uri, headers: _headers));
  Future<dynamic> _post(Uri uri, Object body) =>
      _send(() => _client.post(uri, headers: _headers, body: jsonEncode(body)));
  Future<dynamic> _patch(Uri uri, Object body) => _send(
    () => _client.patch(uri, headers: _headers, body: jsonEncode(body)),
  );
  Future<dynamic> _put(Uri uri, Object body) =>
      _send(() => _client.put(uri, headers: _headers, body: jsonEncode(body)));
  Future<dynamic> _delete(Uri uri) =>
      _send(() => _client.delete(uri, headers: _headers));

  Future<dynamic> _optionalClubMembers(String status) async {
    try {
      return await _get(
        ApiConfig.endpoint('/api/clubs/my/members')
            .replace(queryParameters: {'status': status}),
      );
    } on CampusServiceException catch (error) {
      if (error.statusCode == 404) return const <dynamic>[];
      rethrow;
    }
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(const Duration(seconds: 15));
      return _data(response);
    } on CampusServiceException {
      rethrow;
    } on http.ClientException {
      throw const CampusServiceException(
        'Unable to reach the server. Check CORS, the API address, and backend status.',
      );
    } catch (_) {
      throw const CampusServiceException(
        'The server did not respond in time. Please try again.',
      );
    }
  }

  dynamic _data(http.Response response) {
    dynamic decoded;
    try {
      decoded = response.body.trim().isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } catch (_) {
      throw CampusServiceException(
        'The server returned an invalid JSON response.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final object = decoded is Map<String, dynamic>
          ? decoded
          : <String, dynamic>{};
      final nestedError = _object(object['error']);
      throw CampusServiceException(
        _string(
          object['message'] ?? nestedError['message'] ?? object['error'],
          fallback: 'Request failed (${response.statusCode}).',
        ),
        statusCode: response.statusCode,
      );
    }
    if (decoded is Map<String, dynamic>) {
      if (decoded['success'] == false) {
        final nestedError = _object(decoded['error']);
        throw CampusServiceException(
          _string(
            decoded['message'] ?? nestedError['message'],
            fallback: 'The request was rejected.',
          ),
          statusCode: response.statusCode,
        );
      }
      return decoded.containsKey('data') ? decoded['data'] : decoded;
    }
    return decoded;
  }

  @override
  void close() => _client.close();
}

class MockCampusService implements CampusService {
  MockCampusService()
    : _activities = List<Activity>.from(mockActivities),
      _organizerActivities = List<OrganizerActivityRecord>.from(
        mockOrganizerActivities,
      ),
      _reviews = List<ReviewRecord>.from(mockReviewQueue),
      _clubs = List<ClubRecruitment>.from(mockClubRecruitments),
      _clubMembers = List<ClubMember>.from(mockClubMembers),
      _clubRequests = List<ClubJoinRequest>.from(mockClubJoinRequests);

  final List<Activity> _activities;
  final List<OrganizerActivityRecord> _organizerActivities;
  final List<ReviewRecord> _reviews;
  final List<ClubRecruitment> _clubs;
  final List<ClubMember> _clubMembers;
  final List<ClubJoinRequest> _clubRequests;
  final Map<String, ActivityRegistration> _registrations = {};

  Future<T> _delay<T>(T value) async {
    await Future<void>.delayed(const Duration(milliseconds: 180));
    return value;
  }

  @override
  Future<PageResult<Activity>> getActivities({
    required int page,
    required int pageSize,
    String search = '',
  }) async {
    final query = search.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _activities
        : _activities.where((activity) {
            return activity.title.toLowerCase().contains(query) ||
                activity.location.toLowerCase().contains(query) ||
                activity.category.toLowerCase().contains(query);
          }).toList();
    return _delay(_mockPage(filtered, page, pageSize));
  }

  @override
  Future<List<Activity>> getFeaturedActivities({int limit = 5}) =>
      _delay(_activities.take(limit).toList());

  @override
  Future<Activity> getActivity(String activityId) =>
      _delay(_activities.firstWhere((item) => item.id == activityId));

  @override
  Future<Activity> registerForActivity(String activityId) async {
    final index = _activities.indexWhere((item) => item.id == activityId);
    final current = _activities[index];
    if (current.registrationState == RegistrationState.full) {
      throw const CampusServiceException('This activity is already full.');
    }
    final updated = current.copyWith(
      participants: current.participants + 1,
      registrationState: RegistrationState.registered,
    );
    _activities[index] = updated;
    _registrations[activityId] = ActivityRegistration(
      id: 'registration-$activityId',
      status: 'REGISTERED',
      registeredAt: 'Dec 04 · 10:00',
      activity: updated,
    );
    return _delay(updated);
  }

  @override
  Future<List<String>> getActivityCategories() => _delay(const [
    'Workshop',
    'Technology',
    'Music',
    'Community',
    'Skills',
    'Arts',
    'Culture',
    'Sports',
    'Recruitment',
  ]);

  @override
  Future<List<VenueOption>> getVenues() => _delay(const [
    VenueOption(id: 'venue-001', name: 'Innovation Hall · Room 204'),
    VenueOption(id: 'venue-002', name: 'Engineering Center · Atrium'),
    VenueOption(id: 'venue-003', name: 'South Lawn Stage'),
    VenueOption(id: 'venue-004', name: 'Student Center · Studio B'),
    VenueOption(id: 'venue-005', name: 'Library · Collaboration Room'),
    VenueOption(id: 'venue-006', name: 'Central Campus Square'),
    VenueOption(id: 'venue-007', name: 'Sports Center · Court 3'),
  ]);

  @override
  Future<PageResult<ActivityRegistration>> getMyRegistrations({
    required int page,
    required int pageSize,
  }) {
    final seeded = _activities
        .where((item) => item.registrationState == RegistrationState.registered)
        .map(
          (activity) => _registrations.putIfAbsent(
            activity.id,
            () => ActivityRegistration(
              id: 'registration-${activity.id}',
              status: 'REGISTERED',
              registeredAt: 'Nov 28 · 14:18',
              activity: activity,
            ),
          ),
        )
        .toList();
    return _delay(_mockPage(seeded, page, pageSize));
  }

  @override
  Future<void> cancelRegistration(String registrationId) async {
    final entry = _registrations.values.firstWhere(
      (item) => item.id == registrationId,
    );
    _registrations.remove(entry.activity.id);
    final index = _activities.indexWhere(
      (item) => item.id == entry.activity.id,
    );
    _activities[index] = _activities[index].copyWith(
      participants: (_activities[index].participants - 1).clamp(0, 99999),
      registrationState: RegistrationState.available,
    );
    await _delay(null);
  }

  @override
  Future<List<OrganizerActivityRecord>> getOrganizerActivities() =>
      _delay(List<OrganizerActivityRecord>.from(_organizerActivities));

  @override
  Future<OrganizerActivityRecord> getOrganizerActivity(String activityId) =>
      _delay(
        _organizerActivities.firstWhere(
          (item) => item.activity.id == activityId,
        ),
      );

  @override
  Future<OrganizerActivityRecord> createActivity(Activity activity) async {
    final record = OrganizerActivityRecord(
      activity: activity,
      status: ActivityReviewStatus.pending,
    );
    _organizerActivities.add(record);
    return _delay(record);
  }

  @override
  Future<OrganizerActivityRecord> updateActivity(Activity activity) async {
    final index = _organizerActivities.indexWhere(
      (item) => item.activity.id == activity.id,
    );
    final updated = _organizerActivities[index].copyWith(
      activity: activity,
      status: ActivityReviewStatus.pending,
    );
    _organizerActivities[index] = updated;
    return _delay(updated);
  }

  @override
  Future<void> cancelActivity(String activityId) async {
    _organizerActivities.removeWhere((item) => item.activity.id == activityId);
    await _delay(null);
  }

  @override
  Future<List<ParticipantEntry>> getActivityParticipants(String activityId) {
    final record = _organizerActivities.firstWhere(
      (item) => item.activity.id == activityId,
    );
    return _delay(record.registrations);
  }

  @override
  Future<List<ReviewRecord>> getReviews() =>
      _delay(List<ReviewRecord>.from(_reviews));

  @override
  Future<ReviewRecord> getReview(String reviewId) =>
      _delay(_reviews.firstWhere((item) => item.id == reviewId));

  @override
  Future<ReviewRecord> approveReview(String reviewId, String comment) async {
    final index = _reviews.indexWhere((item) => item.id == reviewId);
    final updated = _reviews[index].copyWith(
      decision: ReviewDecision.approved,
      reviewerComment: comment,
    );
    _reviews[index] = updated;
    return _delay(updated);
  }

  @override
  Future<ReviewRecord> rejectReview(String reviewId, String comment) async {
    final index = _reviews.indexWhere((item) => item.id == reviewId);
    final updated = _reviews[index].copyWith(
      decision: ReviewDecision.rejected,
      reviewerComment: comment,
    );
    _reviews[index] = updated;
    return _delay(updated);
  }

  @override
  Future<List<ClubRecruitment>> getClubs({String search = ''}) async {
    final query = search.trim().toLowerCase();
    return _delay(
      query.isEmpty
          ? List<ClubRecruitment>.from(_clubs)
          : _clubs.where((club) {
              return club.name.toLowerCase().contains(query) ||
                  club.category.toLowerCase().contains(query) ||
                  club.advisor.toLowerCase().contains(query);
            }).toList(),
    );
  }

  @override
  Future<List<ClubRecruitment>> getMyClubs() async {
    final joined = <ClubRecruitment>[
      _clubs[1].copyWith(
        applicationState: ClubApplicationState.joined,
        requestedPosition: ClubPosition.member,
      ),
      _clubs[4].copyWith(
        applicationState: ClubApplicationState.joined,
        requestedPosition: ClubPosition.departmentManager,
      ),
    ];
    return _delay(joined);
  }

  @override
  Future<ClubRecruitment> applyToClub(
    String clubId,
    ClubPosition position,
  ) async {
    final index = _clubs.indexWhere((item) => item.id == clubId);
    final updated = _clubs[index].copyWith(
      applicationState: ClubApplicationState.pending,
      requestedPosition: position,
    );
    _clubs[index] = updated;
    return _delay(updated);
  }

  @override
  Future<OrganizerClubData> getOrganizerClub() => _delay(
    OrganizerClubData(
      club: _clubs.first,
      members: List<ClubMember>.from(_clubMembers),
      requests: List<ClubJoinRequest>.from(_clubRequests),
    ),
  );

  @override
  Future<ClubRecruitment> updateClubRecruitment(ClubRecruitment club) async {
    final index = _clubs.indexWhere((item) => item.id == club.id);
    _clubs[index] = club;
    return _delay(club);
  }

  @override
  Future<ClubMember> approveClubRequest(String requestId) async {
    final request = _clubRequests.firstWhere((item) => item.id == requestId);
    _clubRequests.removeWhere((item) => item.id == requestId);
    final member = ClubMember(
      id: request.id,
      studentId: request.studentId,
      name: request.name,
      position: request.position,
    );
    _clubMembers.add(member);
    return _delay(member);
  }

  @override
  Future<void> rejectClubRequest(String requestId) async {
    _clubRequests.removeWhere((item) => item.id == requestId);
    await _delay(null);
  }

  @override
  Future<ClubMember> changeClubMemberPosition(
    String membershipId,
    ClubPosition position,
  ) async {
    final index = _clubMembers.indexWhere(
      (item) => item.id == membershipId || item.studentId == membershipId,
    );
    final member = ClubMember(
      id: _clubMembers[index].id,
      studentId: _clubMembers[index].studentId,
      name: _clubMembers[index].name,
      position: position,
    );
    _clubMembers[index] = member;
    return _delay(member);
  }

  @override
  Future<void> removeClubMember(String membershipId) async {
    _clubMembers.removeWhere(
      (item) => item.id == membershipId || item.studentId == membershipId,
    );
    await _delay(null);
  }

  @override
  Future<void> reportAccountIssue({
    required String category,
    required String description,
  }) => _delay(null);

  @override
  void close() {}
}

PageResult<T> _mockPage<T>(List<T> values, int page, int pageSize) {
  final start = (page - 1) * pageSize;
  final end = (start + pageSize).clamp(0, values.length);
  final items = start >= values.length ? <T>[] : values.sublist(start, end);
  final pages = values.isEmpty ? 1 : (values.length / pageSize).ceil();
  return PageResult(
    items: items,
    page: page,
    pageSize: pageSize,
    total: values.length,
    totalPages: pages,
  );
}

PageResult<T> _page<T>(
  dynamic data,
  T Function(Map<String, dynamic>) parser, {
  required int page,
  required int pageSize,
}) {
  final object = data is Map<String, dynamic> ? data : <String, dynamic>{};
  final items = _items(data).map(parser).toList();
  final total = _integer(object['total']) ?? items.length;
  final pages =
      _integer(object['totalPages']) ??
      (total == 0 ? 1 : (total / pageSize).ceil());
  return PageResult(
    items: items,
    page: _integer(object['page']) ?? page,
    pageSize: _integer(object['pageSize']) ?? pageSize,
    total: total,
    totalPages: pages,
  );
}

List<Map<String, dynamic>> _items(dynamic data) {
  final source = data is Map<String, dynamic> ? data['items'] : data;
  if (source is! List) return const [];
  return source.whereType<Map>().map((item) {
    return item.map((key, value) => MapEntry('$key', value));
  }).toList();
}

Map<String, dynamic> _object(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry('$key', item));
  }
  return <String, dynamic>{};
}

Activity _activityFromJson(Map<String, dynamic> json) {
  final organizer = _object(json['organizer']);
  final state = _string(json['registrationState'], fallback: 'UNAVAILABLE');
  final start = _string(json['startTime']);
  final end = _string(json['endTime']);
  return Activity(
    id: _string(json['id'] ?? json['activityId']),
    title: _string(
      json['title'] ?? json['activityTitle'],
      fallback: 'Activity',
    ),
    time: start.isEmpty
        ? _string(json['time'], fallback: 'Time to be confirmed')
        : '${_formatDateTime(start)} – ${_formatTime(end)}',
    location: _string(json['location'], fallback: 'Location to be confirmed'),
    category: _string(json['category'], fallback: 'Campus activity'),
    description: _string(json['description'], fallback: 'No description yet.'),
    organizer: _string(
      organizer['clubName'] ?? json['clubName'] ?? json['organizerName'],
      fallback: 'Campus organization',
    ),
    coordinator: _string(
      json['coordinatorName'] ?? json['coordinator'],
      fallback: 'To be confirmed',
    ),
    schedule: _string(json['schedule'], fallback: 'Schedule to be confirmed.'),
    participants: _integer(json['registeredCount']) ?? 0,
    capacity: _integer(json['capacity']) ?? 0,
    registrationState: switch (state.toUpperCase()) {
      'AVAILABLE' => RegistrationState.available,
      'REGISTERED' => RegistrationState.registered,
      'FULL' => RegistrationState.full,
      'CLOSED' => RegistrationState.closed,
      _ => RegistrationState.unavailable,
    },
    paletteIndex: _string(json['id']).hashCode.abs() % 6,
    venueId: _nullableString(json['venueId']),
    startTime: _nullableString(json['startTime']),
    endTime: _nullableString(json['endTime']),
    registrationDeadline: _nullableString(json['registrationDeadline']),
    posterUrl: _normalizeAssetUrl(_nullableString(json['posterUrl'])),
  );
}

ActivityRegistration _registrationFromJson(Map<String, dynamic> json) {
  return ActivityRegistration(
    id: _string(json['id'] ?? json['registrationId']),
    status: _string(json['status'], fallback: 'REGISTERED'),
    registeredAt: _formatDateTime(_string(json['registeredAt'])),
    activity: _activityFromJson(_object(json['activity'])),
  );
}

OrganizerActivityRecord _organizerRecordFromJson(Map<String, dynamic> json) {
  final activityJson = json.containsKey('activity')
      ? _object(json['activity'])
      : json;
  final statusValue = _string(
    json['status'] ?? activityJson['status'],
    fallback: 'PENDING',
  );
  return OrganizerActivityRecord(
    activity: _activityFromJson(activityJson),
    status: switch (statusValue.toUpperCase()) {
      'APPROVED' => ActivityReviewStatus.approved,
      'REJECTED' => ActivityReviewStatus.rejected,
      _ => ActivityReviewStatus.pending,
    },
    reviewerComment: _nullableString(
      json['reviewerComment'] ?? activityJson['reviewerComment'],
    ),
  );
}

ReviewRecord _reviewFromJson(Map<String, dynamic> json) {
  final activityJson = json.containsKey('activity')
      ? _object(json['activity'])
      : json;
  final activity = _activityFromJson(activityJson);
  final decision = _string(json['decision'], fallback: 'PENDING');
  final conflicts = _items(json['conflicts']);
  return ReviewRecord(
    id: _string(
      json['id'] ?? json['reviewId'] ?? json['activityId'] ?? activity.id,
    ),
    activity: activity,
    submittedAt: _formatDateTime(_string(json['submittedAt'])),
    hasPoster:
        json['hasPoster'] == true ||
        activityJson['hasPoster'] == true ||
        (activity.posterUrl ?? '').isNotEmpty,
    hasVenueConflict: json['hasVenueConflict'] == true || conflicts.isNotEmpty,
    conflictMessage: conflicts.isEmpty
        ? _nullableString(json['conflictMessage'])
        : _nullableString(conflicts.first['message']),
    decision: switch (decision.toUpperCase()) {
      'APPROVED' => ReviewDecision.approved,
      'REJECTED' => ReviewDecision.rejected,
      _ => ReviewDecision.pending,
    },
    reviewerComment: _nullableString(json['reviewerComment']),
  );
}

ClubRecruitment _clubFromJson(Map<String, dynamic> json) {
  final application = _string(
    json['myMembershipStatus'] ?? json['applicationState'],
    fallback: 'AVAILABLE',
  );
  final requested = _nullableString(
    json['myRequestedPosition'] ?? json['requestedPosition'],
  );
  final recruitmentOpen =
      json['isRecruiting'] ?? json['recruitmentOpen'] ?? json['isOpen'];
  final recruitmentStatus = _string(json['recruitmentStatus']);
  return ClubRecruitment(
    id: _string(json['id'] ?? json['clubId'] ?? json['clubName']),
    name: _string(json['name'] ?? json['clubName'], fallback: 'Campus club'),
    category: _string(json['category'], fallback: 'Community'),
    description: _string(json['description'], fallback: 'No introduction yet.'),
    advisor: _string(
      json['advisor'] ?? json['advisorName'],
      fallback: 'To be confirmed',
    ),
    members: _integer(json['memberCount'] ?? json['members']) ?? 0,
    capacity: _integer(json['capacity']) ?? 0,
    paletteIndex:
        _string(json['id'] ?? json['clubId'] ?? json['clubName']).hashCode
            .abs() %
        6,
    requestedPosition: requested == null ? null : _position(requested),
    posterUrl: _normalizeAssetUrl(_nullableString(json['posterUrl'])),
    applicationState:
        recruitmentOpen == false ||
            const {
              'CLOSED',
              'INACTIVE',
              'NOT_ACCEPTING',
            }.contains(recruitmentStatus.toUpperCase())
        ? ClubApplicationState.closed
        : switch (application.toUpperCase()) {
            'PENDING' => ClubApplicationState.pending,
            'JOINED' || 'APPROVED' => ClubApplicationState.joined,
            'FULL' => ClubApplicationState.full,
            _ => ClubApplicationState.available,
          },
  );
}

ClubMember _clubMemberFromJson(Map<String, dynamic> json) {
  final user = _object(json['participant'] ?? json['user']);
  return ClubMember(
    id: _string(json['id'] ?? json['membershipId']),
    studentId: _string(json['studentId'] ?? user['studentId'], fallback: '—'),
    name: _string(
      json['name'] ?? json['displayName'] ?? user['displayName'],
      fallback: 'Unknown member',
    ),
    position: _position(_string(json['position'], fallback: 'MEMBER')),
  );
}

ClubJoinRequest _clubRequestFromJson(Map<String, dynamic> json) {
  final participant = _object(json['participant']);
  return ClubJoinRequest(
    id: _string(json['id'] ?? json['applicationId']),
    studentId: _string(
      json['studentId'] ?? participant['studentId'],
      fallback: '—',
    ),
    name: _string(
      json['name'] ?? json['displayName'] ?? participant['displayName'],
      fallback: 'Unknown applicant',
    ),
    position: _position(_string(json['position'], fallback: 'MEMBER')),
    appliedAt: _formatDateTime(_string(json['appliedAt'] ?? json['createdAt'])),
  );
}

ClubPosition _position(String value) => switch (value.toUpperCase()) {
  'DEPARTMENT_MANAGER' => ClubPosition.departmentManager,
  'CLUB_MANAGER' => ClubPosition.clubManager,
  _ => ClubPosition.member,
};

String _string(dynamic value, {String fallback = ''}) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty || text.toLowerCase() == 'null' ? fallback : text;
}

String? _nullableString(dynamic value) {
  final text = _string(value);
  return text.isEmpty ? null : text;
}

int? _integer(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}

String _formatDateTime(String value) {
  final parsed = DateTime.tryParse(value)?.toLocal();
  if (parsed == null) return value.isEmpty ? 'Time not available' : value;
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[parsed.month - 1]} ${parsed.day.toString().padLeft(2, '0')} · ${_two(parsed.hour)}:${_two(parsed.minute)}';
}

String _formatTime(String value) {
  final parsed = DateTime.tryParse(value)?.toLocal();
  return parsed == null ? value : '${_two(parsed.hour)}:${_two(parsed.minute)}';
}

String _two(int value) => value.toString().padLeft(2, '0');

String _isoDateTime(String value) {
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  String two(int number) => number.toString().padLeft(2, '0');
  return '${parsed.year}-${two(parsed.month)}-${two(parsed.day)}T'
      '${two(parsed.hour)}:${two(parsed.minute)}:${two(parsed.second)}';
}

MediaType _posterMediaType(String? fileName) {
  final extension = (fileName ?? '').split('.').last.toLowerCase();
  return switch (extension) {
    'png' => MediaType('image', 'png'),
    'webp' => MediaType('image', 'webp'),
    _ => MediaType('image', 'jpeg'),
  };
}

String? _normalizeAssetUrl(String? value) {
  if (value == null || value.isEmpty) return null;
  final base = Uri.parse(ApiConfig.baseUrl);
  final parsed = Uri.tryParse(value);
  if (parsed == null) return value;
  if (!parsed.hasScheme) {
    return base
        .resolve(value.startsWith('/') ? value.substring(1) : value)
        .toString();
  }
  if ((parsed.host == 'localhost' || parsed.host == '127.0.0.1') &&
      base.host != parsed.host) {
    return parsed
        .replace(
          scheme: base.scheme,
          host: base.host,
          port: base.hasPort ? base.port : null,
        )
        .toString();
  }
  return value;
}
