import 'package:dio/dio.dart';
import '../../../../core/network_client.dart';
import '../../../planner/data/planner_local_store.dart';
import '../models/social_user_models.dart';

class FriendsRepository {
  final NetworkClient _networkClient;
  final PlannerLocalStore _localStore;

  static const String _friendsCacheKey = 'phase6_friends_cache';

  FriendsRepository(this._networkClient, [PlannerLocalStore? localStore])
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

  Future<PagedUsersModel> discoverUsers({
    String? query,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      final response = await _networkClient.dio.get(
        'friends/discover',
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'query': query.trim(),
          'page': page,
          'pageSize': pageSize,
        },
      );
      return PagedUsersModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to search users'));
    }
  }

  Future<PublicUserModel> getPublicProfile(String userId) async {
    try {
      final response = await _networkClient.dio.get('friends/users/$userId');
      return PublicUserModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load user profile'));
    }
  }

  Future<List<FriendModel>> getFriends({String? search}) async {
    try {
      final response = await _networkClient.dio.get(
        'friends',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        },
      );
      final List<dynamic> data = response.data;
      final friends = data
          .map((e) => FriendModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (search == null || search.trim().isEmpty) {
        await _localStore.writeJsonList(
          _friendsCacheKey,
          friends.map((f) => f.toJson()).toList(),
        );
      }
      return friends;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final cached = await _localStore.readJsonList(_friendsCacheKey);
        final list = cached.map(FriendModel.fromJson).toList();
        if (search != null && search.trim().isNotEmpty) {
          final term = search.trim().toLowerCase();
          return list
              .where((f) =>
                  f.displayName.toLowerCase().contains(term) ||
                  f.publicCode.toLowerCase().contains(term))
              .toList();
        }
        return list;
      }
      throw Exception(_extractError(e, 'Failed to load friends'));
    }
  }

  Future<List<FriendRequestModel>> getIncomingRequests() async {
    try {
      final response = await _networkClient.dio.get('friends/requests/incoming');
      final List<dynamic> data = response.data;
      return data
          .map((e) => FriendRequestModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load incoming requests'));
    }
  }

  Future<List<FriendRequestModel>> getOutgoingRequests() async {
    try {
      final response = await _networkClient.dio.get('friends/requests/outgoing');
      final List<dynamic> data = response.data;
      return data
          .map((e) => FriendRequestModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load sent requests'));
    }
  }

  Future<FriendRequestModel> sendFriendRequest(String targetUserId) async {
    try {
      final response = await _networkClient.dio.post(
        'friends/requests',
        data: {'targetUserId': targetUserId},
      );
      return FriendRequestModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to send friend request'));
    }
  }

  Future<FriendRequestModel> acceptRequest(String friendshipId) async {
    try {
      final response = await _networkClient.dio.post('friends/requests/$friendshipId/accept');
      return FriendRequestModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to accept request'));
    }
  }

  Future<void> rejectRequest(String friendshipId) async {
    try {
      await _networkClient.dio.post('friends/requests/$friendshipId/reject');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to reject request'));
    }
  }

  Future<void> cancelRequest(String friendshipId) async {
    try {
      await _networkClient.dio.delete('friends/requests/$friendshipId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to cancel request'));
    }
  }

  Future<void> removeFriend(String friendUserId) async {
    try {
      await _networkClient.dio.delete('friends/$friendUserId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to remove friend'));
    }
  }

  Future<List<PublicUserModel>> getBlockedUsers() async {
    try {
      final response = await _networkClient.dio.get('friends/blocked');
      final List<dynamic> data = response.data;
      return data
          .map((e) => PublicUserModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load blocked users'));
    }
  }

  Future<void> blockUser(String targetUserId) async {
    try {
      await _networkClient.dio.post('friends/block/$targetUserId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to block user'));
    }
  }

  Future<void> unblockUser(String targetUserId) async {
    try {
      await _networkClient.dio.delete('friends/block/$targetUserId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to unblock user'));
    }
  }

  Future<Map<String, UserPresenceModel>> getFriendsPresence() async {
    try {
      final response = await _networkClient.dio.get('friends/presence');
      final List<dynamic> data = response.data;
      final map = <String, UserPresenceModel>{};
      for (final item in data) {
        final p = UserPresenceModel.fromJson(Map<String, dynamic>.from(item as Map));
        map[p.userId] = p;
      }
      return map;
    } on DioException catch (e) {
      if (_isOfflineError(e)) return {};
      throw Exception(_extractError(e, 'Failed to load friend presence'));
    }
  }
}
