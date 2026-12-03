import 'package:dio/dio.dart';
import '../../../../core/network_client.dart';
import '../models/notification_models.dart';

class NotificationsRepository {
  final NetworkClient _networkClient;

  NotificationsRepository(this._networkClient);

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map &&
        data['error'] != null &&
        data['error'].toString().isNotEmpty) {
      return data['error'].toString();
    }
    return fallback;
  }

  Future<PagedNotificationsModel> getNotifications({
    int page = 1,
    int pageSize = 20,
    bool unreadOnly = false,
  }) async {
    try {
      final response = await _networkClient.dio.get(
        'notifications',
        queryParameters: {
          'page': page,
          'pageSize': pageSize,
          'unreadOnly': unreadOnly,
        },
      );
      return PagedNotificationsModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load notifications'));
    }
  }

  Future<int> getUnreadCount() async {
    try {
      final response =
          await _networkClient.dio.get('notifications/unread-count');
      final data = Map<String, dynamic>.from(response.data as Map);
      return (data['unreadCount'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load unread count'));
    }
  }

  Future<AppNotificationModel> markAsRead(String id) async {
    try {
      final response =
          await _networkClient.dio.post('notifications/$id/read');
      return AppNotificationModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to mark notification read'));
    }
  }

  Future<int> markAllAsRead() async {
    try {
      final response = await _networkClient.dio.post('notifications/read-all');
      final data = Map<String, dynamic>.from(response.data as Map);
      return (data['markedCount'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to mark all read'));
    }
  }

  Future<void> deleteNotification(String id) async {
    try {
      await _networkClient.dio.delete('notifications/$id');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to delete notification'));
    }
  }

  Future<void> deleteAll() async {
    try {
      await _networkClient.dio.delete('notifications');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to clear notifications'));
    }
  }

  Future<NotificationPreferenceModel> getPreferences() async {
    try {
      final response =
          await _networkClient.dio.get('notifications/preferences');
      return NotificationPreferenceModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to load preferences'));
    }
  }

  Future<NotificationPreferenceModel> updatePreferences(
    NotificationPreferenceModel pref,
  ) async {
    try {
      final response = await _networkClient.dio.put(
        'notifications/preferences',
        data: pref.toJson(),
      );
      return NotificationPreferenceModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to save preferences'));
    }
  }
}
