import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_on_track/features/social/data/models/social_user_models.dart';
import 'package:mind_on_track/features/social/data/models/study_group_models.dart';
import 'package:mind_on_track/features/social/presentation/providers/study_groups_providers.dart';
import 'package:mind_on_track/features/social/presentation/screens/group_activity_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/group_details_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/group_leaderboard_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/social_hub_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 6D & 6E Presence, Activity, Study Room & Leaderboard', () {
    final group = StudyGroupSummaryModel(
      id: 'g-1',
      name: 'Algorithms Squad',
      description: 'Daily LeetCode & DP',
      visibility: 'Private',
      memberCount: 5,
      maxMembers: 20,
      ownerId: 'u-1',
      classroomRoomCode: 'grp-abc123',
      myMembershipStatus: 'Active',
      myRole: 'Owner',
    );

    testWidgets('GroupDetailsScreen shows online presence and Enter Group Study Room', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyGroupDetailsProvider('g-1').overrideWith((ref) async => group),
            groupPresenceProvider('g-1').overrideWith(
              (ref) async => {
                'u-1': UserPresenceModel(
                  userId: 'u-1',
                  isOnline: true,
                  activityState: 'InGroupStudyRoom',
                ),
                'u-2': UserPresenceModel(
                  userId: 'u-2',
                  isOnline: false,
                  activityState: 'Offline',
                ),
              },
            ),
          ],
          child: MaterialApp(home: GroupDetailsScreen(group: group)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Algorithms Squad'), findsAtLeastNWidgets(1));
      expect(find.text('1 online'), findsOneWidget);
      expect(find.text('Enter Group Study Room'), findsOneWidget);
    });

    testWidgets('GroupActivityScreen renders activity events', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            groupActivityProvider('g-1').overrideWith(
              (ref) async => [
                GroupActivityEventModel(
                  id: 'ev-1',
                  groupId: 'g-1',
                  eventType: 'SessionCompleted',
                  summary: 'Alice completed a 50m study session',
                ),
              ],
            ),
          ],
          child: const MaterialApp(
            home: GroupActivityScreen(
              groupId: 'g-1',
              groupName: 'Algorithms Squad',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alice completed a 50m study session'), findsOneWidget);
    });

    testWidgets('GroupLeaderboardScreen renders weekly/monthly rankings', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            groupStatsProvider((groupId: 'g-1', period: 'Weekly')).overrideWith(
              (ref) async => GroupStatsModel(
                groupId: 'g-1',
                period: 'Weekly',
                totalGroupMinutes: 210,
                totalSessions: 4,
                leaderboard: [
                  GroupLeaderboardEntryModel(
                    rank: 1,
                    userId: 'u-2',
                    displayName: 'Bob',
                    publicCode: 'BOB2',
                    totalMinutes: 120,
                    sessionCount: 2,
                  ),
                  GroupLeaderboardEntryModel(
                    rank: 2,
                    userId: 'u-1',
                    displayName: 'Alice',
                    publicCode: 'AL1',
                    totalMinutes: 90,
                    sessionCount: 2,
                  ),
                ],
              ),
            ),
          ],
          child: const MaterialApp(
            home: GroupLeaderboardScreen(
              groupId: 'g-1',
              groupName: 'Algorithms Squad',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('210 min'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('120 min'), findsOneWidget);
    });

    testWidgets('SocialHubScreen renders my groups and quick actions', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            myStudyGroupsProvider.overrideWith((ref) async => [group]),
          ],
          child: const MaterialApp(home: SocialHubScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Social & Study Groups'), findsOneWidget);
      expect(find.text('Algorithms Squad'), findsOneWidget);
      expect(find.text('Discover Groups'), findsOneWidget);
      expect(find.text('Find Friends'), findsOneWidget);
    });
  });
}
