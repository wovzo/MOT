import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_on_track/features/social/data/models/study_group_models.dart';
import 'package:mind_on_track/features/social/presentation/providers/study_groups_providers.dart';
import 'package:mind_on_track/features/social/presentation/screens/create_group_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/discover_groups_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 6B Study Groups', () {
    testWidgets('DiscoverStudyGroupsScreen renders public groups and join policies', (tester) async {
      final groups = [
        StudyGroupSummaryModel(
          id: 'g1',
          name: 'Calculus Study Club',
          description: 'Daily integration practice',
          subjectCategory: 'Math',
          visibility: 'Public',
          joinPolicy: 'Open',
          memberCount: 12,
          maxMembers: 50,
          ownerId: 'u1',
          ownerDisplayName: 'Alice',
        ),
        StudyGroupSummaryModel(
          id: 'g2',
          name: 'Organic Chem Honours',
          visibility: 'Public',
          joinPolicy: 'ApprovalRequired',
          memberCount: 8,
          maxMembers: 20,
          ownerId: 'u2',
          ownerDisplayName: 'Bob',
          myMembershipStatus: 'PendingRequest',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoverPublicGroupsProvider.overrideWith(
              (ref) async => PagedStudyGroupsModel(
                items: groups,
                page: 1,
                pageSize: 20,
                totalCount: 2,
                hasMore: false,
              ),
            ),
          ],
          child: const MaterialApp(home: DiscoverStudyGroupsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Calculus Study Club'), findsOneWidget);
      expect(find.text('Join'), findsOneWidget);
      expect(find.text('Requested'), findsOneWidget);
    });

    testWidgets('CreateStudyGroupScreen renders Public/Private and Open/Approval controls', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: CreateStudyGroupScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create Study Group'), findsOneWidget);
      expect(find.text('Public'), findsOneWidget);
      expect(find.text('Private'), findsOneWidget);
      expect(find.text('Open Join'), findsOneWidget);

      await tester.tap(find.text('Private'));
      await tester.pumpAndSettle();
      expect(
        find.text('Private groups are hidden from discovery and require invitations.'),
        findsOneWidget,
      );
    });
  });
}
