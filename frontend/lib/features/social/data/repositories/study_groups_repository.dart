import 'package:dio/dio.dart';
import '../../../../core/network_client.dart';
import '../../../planner/data/planner_local_store.dart';
import '../models/social_user_models.dart';
import '../models/study_group_models.dart';

class StudyGroupsRepository {
  final NetworkClient _networkClient;
  final PlannerLocalStore _localStore;

  static const String _myGroupsCacheKey = 'phase6_my_groups_cache';

  StudyGroupsRepository(this._networkClient, [PlannerLocalStore? localStore])
      : _localStore = localStore ?? PlannerLocalStore();

  bool _isOfflineError(DioException e) {
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout;
  }

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['error'] != null && data['error'].toString().isNotEmpty) {
      return data['error'].toString();
    }
    return fallback;
  }

  Future<PagedStudyGroupsModel> discoverPublicGroups({
    String? query,
    String? subjectCategory,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _networkClient.dio.get(
        'studygroups/discover',
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
          if (subjectCategory != null && subjectCategory.trim().isNotEmpty)
            'subjectCategory': subjectCategory.trim(),
          'page': page,
          'pageSize': pageSize,
        },
      );
      return PagedStudyGroupsModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to discover study groups'));
    }
  }

  Future<List<StudyGroupSummaryModel>> getMyGroups() async {
    try {
      final response = await _networkClient.dio.get('studygroups/my');
      final List<dynamic> data = response.data;
      final groups = data
          .map((e) => StudyGroupSummaryModel.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList();
      await _localStore.writeJsonList(
        _myGroupsCacheKey,
        groups.map((g) => g.toJson()).toList(),
      );
      return groups;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final cached = await _localStore.readJsonList(_myGroupsCacheKey);
        return cached.map(StudyGroupSummaryModel.fromJson).toList();
      }
      throw Exception(_extractError(e, 'Failed to load your study groups'));
    }
  }

  Future<StudyGroupSummaryModel> getGroupDetails(String groupId) async {
    try {
      final response = await _networkClient.dio.get('studygroups/$groupId');
      final model = StudyGroupSummaryModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      await _localStore.writeJsonMap('phase6_group_$groupId', model.toJson());
      return model;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final cached = await _localStore.readJsonMap('phase6_group_$groupId');
        if (cached != null) return StudyGroupSummaryModel.fromJson(cached);
      }
      throw Exception(_extractError(e, 'Failed to load study group details'));
    }
  }

  Future<StudyGroupSummaryModel> createGroup({
    required String name,
    String? description,
    String? subjectCategory,
    String? avatarUrl,
    String visibility = 'Public',
    String joinPolicy = 'Open',
    int maxMembers = 50,
  }) async {
    try {
      final response = await _networkClient.dio.post(
        'studygroups',
        data: {
          'name': name,
          'description': description,
          'subjectCategory': subjectCategory,
          'avatarUrl': avatarUrl,
          'visibility': visibility,
          'joinPolicy': joinPolicy,
          'maxMembers': maxMembers,
        },
      );
      return StudyGroupSummaryModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to create study group'));
    }
  }

  Future<String> joinPublicGroup(String groupId, {String? message}) async {
    try {
      final response = await _networkClient.dio.post(
        'studygroups/$groupId/join',
        data: {'message': message},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      return (data['outcome'] ?? 'Joined').toString();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to join study group'));
    }
  }

  // --- Phase 6C: Invitations, Join Requests & Member Management ---

  Future<List<GroupInvitationModel>> getMyInvitations() async {
    try {
      final response = await _networkClient.dio.get('studygroups/invitations/me');
      final List<dynamic> data = response.data;
      return data
          .map((e) => GroupInvitationModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load invitations'));
    }
  }

  Future<List<GroupInvitationModel>> getGroupInvitations(String groupId) async {
    try {
      final response = await _networkClient.dio.get('studygroups/$groupId/invitations');
      final List<dynamic> data = response.data;
      return data
          .map((e) => GroupInvitationModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load group invitations'));
    }
  }

  Future<GroupInvitationModel> inviteFriend(String groupId, String inviteeUserId) async {
    try {
      final response = await _networkClient.dio.post(
        'studygroups/$groupId/invitations',
        data: {'inviteeUserId': inviteeUserId},
      );
      return GroupInvitationModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to send invitation'));
    }
  }

  Future<void> acceptInvitation(String invitationId) async {
    try {
      await _networkClient.dio.post('studygroups/invitations/$invitationId/accept');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to accept invitation'));
    }
  }

  Future<void> rejectInvitation(String invitationId) async {
    try {
      await _networkClient.dio.post('studygroups/invitations/$invitationId/reject');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to reject invitation'));
    }
  }

  Future<void> cancelInvitation(String invitationId) async {
    try {
      await _networkClient.dio.delete('studygroups/invitations/$invitationId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to cancel invitation'));
    }
  }

  Future<List<GroupJoinRequestModel>> getJoinRequests(String groupId) async {
    try {
      final response = await _networkClient.dio.get('studygroups/$groupId/join-requests');
      final List<dynamic> data = response.data;
      return data
          .map((e) => GroupJoinRequestModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load join requests'));
    }
  }

  Future<void> approveJoinRequest(String requestId) async {
    try {
      await _networkClient.dio.post('studygroups/join-requests/$requestId/approve');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to approve join request'));
    }
  }

  Future<void> rejectJoinRequest(String requestId) async {
    try {
      await _networkClient.dio.post('studygroups/join-requests/$requestId/reject');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to reject join request'));
    }
  }

  Future<List<GroupMemberModel>> getMembers(String groupId, {String? search}) async {
    try {
      final response = await _networkClient.dio.get(
        'studygroups/$groupId/members',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final List<dynamic> data = response.data;
      return data
          .map((e) => GroupMemberModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load members'));
    }
  }

  Future<void> updateMemberRole(String groupId, String targetUserId, String role) async {
    try {
      await _networkClient.dio.put(
        'studygroups/$groupId/members/$targetUserId/role',
        data: {'role': role},
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to update member role'));
    }
  }

  Future<void> removeMember(String groupId, String targetUserId) async {
    try {
      await _networkClient.dio.delete('studygroups/$groupId/members/$targetUserId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to remove member'));
    }
  }

  Future<void> leaveGroup(String groupId) async {
    try {
      await _networkClient.dio.post('studygroups/$groupId/leave');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to leave group'));
    }
  }

  Future<void> transferOwnership(String groupId, String newOwnerUserId) async {
    try {
      await _networkClient.dio.post(
        'studygroups/$groupId/transfer-ownership',
        data: {'newOwnerUserId': newOwnerUserId},
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to transfer ownership'));
    }
  }

  // --- Phase 6D: Presence & Group Activity ---

  Future<Map<String, UserPresenceModel>> getGroupPresence(String groupId) async {
    try {
      final response = await _networkClient.dio.get('studygroups/$groupId/presence');
      final List<dynamic> data = response.data;
      final map = <String, UserPresenceModel>{};
      for (final item in data) {
        final p = UserPresenceModel.fromJson(Map<String, dynamic>.from(item as Map));
        map[p.userId] = p;
      }
      return map;
    } on DioException catch (e) {
      if (_isOfflineError(e)) return {};
      throw Exception(_extractError(e, 'Failed to load group presence'));
    }
  }

  Future<List<GroupActivityEventModel>> getGroupActivity(
    String groupId, {
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _networkClient.dio.get(
        'studygroups/$groupId/activity',
        queryParameters: {'page': page, 'pageSize': pageSize},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final raw = data['items'] is List ? data['items'] as List : const [];
      final events = raw
          .map((e) => GroupActivityEventModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (page == 1) {
        await _localStore.writeJsonList(
          'phase6_group_activity_$groupId',
          events.map((e) => e.toJson()).toList(),
        );
      }
      return events;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final cached = await _localStore.readJsonList('phase6_group_activity_$groupId');
        return cached.map(GroupActivityEventModel.fromJson).toList();
      }
      throw Exception(_extractError(e, 'Failed to load group activity'));
    }
  }

  // --- Phase 6E: Group Study Room & Leaderboards ---

  Future<GroupStatsModel> getGroupStats(
    String groupId, {
    String period = 'Weekly',
  }) async {
    try {
      final response = await _networkClient.dio.get(
        'studygroups/$groupId/stats',
        queryParameters: {
          'period': period,
          'timeZoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        },
      );
      return GroupStatsModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load group statistics'));
    }
  }

  Future<String> joinGroupStudyRoom(String groupId) async {
    try {
      final response = await _networkClient.dio.post(
        'studygroups/$groupId/study-room/join',
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      return (data['roomCode'] ?? '').toString();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to join group study room'));
    }
  }
}
