import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../planner/presentation/screens/exams_screen.dart';
import '../../../planner/presentation/screens/revisions_screen.dart';
import '../../../social/presentation/screens/friends_hub_screen.dart';
import '../../../social/presentation/screens/social_hub_screen.dart';
import '../../../tasks/presentation/screens/task_dashboard_screen.dart';
import '../../../timer/presentation/screens/timer_screen.dart';
import '../../data/models/notification_models.dart';
import '../providers/notifications_providers.dart';
import 'notification_preferences_screen.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Friends':
        return Icons.person_add;
      case 'Groups':
        return Icons.groups;
      case 'Tasks':
        return Icons.check_circle_outline;
      case 'Exams':
        return Icons.school;
      case 'Revisions':
        return Icons.history_edu;
      default:
        return Icons.timer;
    }
  }

  void _navigateForNotification(
    BuildContext context,
    AppNotificationModel item,
  ) {
    Widget? target;
    switch (item.category) {
      case 'Friends':
        target = const FriendsHubScreen();
        break;
      case 'Groups':
        target = const SocialHubScreen();
        break;
      case 'Tasks':
        target = const TaskDashboardScreen();
        break;
      case 'Exams':
        target = const ExamsScreen();
        break;
      case 'Revisions':
        target = const RevisionsScreen();
        break;
      case 'Study':
        target = const TimerScreen();
        break;
    }
    if (target != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => target!));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadOnly = ref.watch(notificationsUnreadOnlyProvider);
    final pageAsync = ref.watch(notificationsPageProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all, color: AppTheme.growthTeal),
            tooltip: 'Mark all read',
            onPressed: () async {
              await ref.read(notificationsRepositoryProvider).markAllAsRead();
              ref.invalidate(notificationsPageProvider);
              ref.invalidate(unreadNotificationCountProvider);
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.white70),
            tooltip: 'Notification Preferences',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const NotificationPreferencesScreen(),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('All'),
                  selected: !unreadOnly,
                  selectedColor: AppTheme.focusPurple,
                  onSelected: (_) => ref
                      .read(notificationsUnreadOnlyProvider.notifier)
                      .state = false,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Unread'),
                  selected: unreadOnly,
                  selectedColor: AppTheme.focusPurple,
                  onSelected: (_) => ref
                      .read(notificationsUnreadOnlyProvider.notifier)
                      .state = true,
                ),
              ],
            ),
          ),
          Expanded(
            child: pageAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Failed to load notifications: $err',
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(notificationsPageProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (paged) {
                if (paged.items.isEmpty) {
                  return const Center(
                    child: Text(
                      'You are all caught up!',
                      style: TextStyle(color: Colors.white60, fontSize: 15),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(notificationsPageProvider);
                    ref.invalidate(unreadNotificationCountProvider);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: paged.items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, idx) {
                      final n = paged.items[idx];
                      return Material(
                        color: n.isRead
                            ? AppTheme.surfaceCard.withValues(alpha: 0.65)
                            : AppTheme.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: n.isRead
                              ? BorderSide.none
                              : BorderSide(
                                  color: AppTheme.focusPurple
                                      .withValues(alpha: 0.5),
                                ),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: n.isRead
                                ? Colors.white10
                                : AppTheme.focusPurple.withValues(alpha: 0.25),
                            child: Icon(
                              _categoryIcon(n.category),
                              color: n.isRead
                                  ? Colors.white54
                                  : AppTheme.growthTeal,
                            ),
                          ),
                          title: Text(
                            n.title,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: n.isRead
                                  ? FontWeight.normal
                                  : FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            n.message,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.white38,
                              size: 20,
                            ),
                            onPressed: () async {
                              await ref
                                  .read(notificationsRepositoryProvider)
                                  .deleteNotification(n.id);
                              ref.invalidate(notificationsPageProvider);
                              ref.invalidate(unreadNotificationCountProvider);
                            },
                          ),
                          onTap: () async {
                            if (!n.isRead) {
                              await ref
                                  .read(notificationsRepositoryProvider)
                                  .markAsRead(n.id);
                              ref.invalidate(notificationsPageProvider);
                              ref.invalidate(unreadNotificationCountProvider);
                            }
                            if (context.mounted) {
                              _navigateForNotification(context, n);
                            }
                          },
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
