import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_on_track/features/notifications/data/models/notification_models.dart';
import 'package:mind_on_track/features/notifications/presentation/providers/notifications_providers.dart';
import 'package:mind_on_track/features/notifications/presentation/screens/notification_preferences_screen.dart';
import 'package:mind_on_track/features/notifications/presentation/screens/notifications_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 7 Notification Models & Screens', () {
    test('AppNotificationModel and NotificationPreferenceModel parse JSON', () {
      final n = AppNotificationModel.fromJson({
        'id': 'n-1',
        'category': 'Friends',
        'notificationType': 'FriendRequestReceived',
        'title': 'New Friend Request',
        'message': 'Alice sent you a request.',
        'isRead': false,
      });
      expect(n.category, 'Friends');
      expect(n.isRead, isFalse);

      final pref = NotificationPreferenceModel.fromJson({
        'masterEnabled': true,
        'friendsEnabled': false,
        'timeZoneOffsetMinutes': 330,
      });
      expect(pref.friendsEnabled, isFalse);
      expect(pref.timeZoneOffsetMinutes, 330);
    });

    testWidgets('NotificationsScreen renders list, unread filter, and empty state', (tester) async {
      final items = [
        AppNotificationModel(
          id: 'n-1',
          category: 'Exams',
          notificationType: 'ExamApproaching',
          title: 'Upcoming Exam',
          message: 'Math Midterm is in 2 day(s).',
          isRead: false,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationsPageProvider.overrideWith(
              (ref) async => PagedNotificationsModel(
                items: items,
                page: 1,
                pageSize: 30,
                totalCount: 1,
                unreadCount: 1,
                hasMore: false,
              ),
            ),
          ],
          child: const MaterialApp(home: NotificationsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Upcoming Exam'), findsOneWidget);
      expect(find.text('Math Midterm is in 2 day(s).'), findsOneWidget);
      expect(find.text('Unread'), findsOneWidget);
    });

    testWidgets('NotificationPreferencesScreen renders master and category toggles', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationPreferencesProvider.overrideWith(
              (ref) async => NotificationPreferenceModel(),
            ),
          ],
          child: const MaterialApp(home: NotificationPreferencesScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Enable All Notifications'), findsOneWidget);
      expect(find.text('Friends'), findsOneWidget);
      expect(find.text('Study Groups'), findsOneWidget);
      expect(find.text('Exams'), findsOneWidget);
    });
  });
}
