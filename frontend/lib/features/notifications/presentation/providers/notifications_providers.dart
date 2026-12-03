import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/notification_models.dart';
import '../../data/repositories/notifications_repository.dart';
import '../../data/services/local_notification_service.dart';

final notificationsRepositoryProvider =
    Provider<NotificationsRepository>((ref) {
  return NotificationsRepository(ref.watch(networkClientProvider));
});

final localNotificationServiceProvider =
    Provider<LocalNotificationService>((ref) {
  return LocalNotificationService();
});

final notificationsUnreadOnlyProvider = StateProvider<bool>((ref) => false);

final notificationsPageProvider =
    FutureProvider.autoDispose<PagedNotificationsModel>((ref) async {
  final unreadOnly = ref.watch(notificationsUnreadOnlyProvider);
  return ref
      .watch(notificationsRepositoryProvider)
      .getNotifications(page: 1, pageSize: 30, unreadOnly: unreadOnly);
});

final unreadNotificationCountProvider =
    FutureProvider.autoDispose<int>((ref) async {
  return ref.watch(notificationsRepositoryProvider).getUnreadCount();
});

final notificationPreferencesProvider =
    FutureProvider.autoDispose<NotificationPreferenceModel>((ref) async {
  return ref.watch(notificationsRepositoryProvider).getPreferences();
});
