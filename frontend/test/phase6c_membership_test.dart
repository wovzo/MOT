import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_on_track/features/social/data/models/study_group_models.dart';
import 'package:mind_on_track/features/social/presentation/providers/study_groups_providers.dart';
import 'package:mind_on_track/features/social/presentation/screens/group_invitations_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/group_members_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 6C Invitations & Member Management', () {
    testWidgets('GroupInvitationsScreen renders received invitations', (tester) async {
      final inv = GroupInvitationModel(
        id: 'inv-1',
        groupId: 'g-1',
        groupName: 'Private Med Group',
        inviterId: 'u-1',
        inviterName: 'Alice',
        inviteeId: 'u-2',
        inviteeName: 'Bob',
        status: 'Pending',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            myGroupInvitationsProvider.overrideWith((ref) async => [inv]),
          ],
          child: const MaterialApp(home: GroupInvitationsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Private Med Group'), findsOneWidget);
      expect(find.text('Invited by Alice • Private'), findsOneWidget);
    });

    testWidgets('GroupMembersScreen renders members and join requests tabs for Owner', (tester) async {
      final group = StudyGroupSummaryModel(
        id: 'g-1',
        name: 'Math Circle',
        ownerId: 'u-1',
        myMembershipStatus: 'Active',
        myRole: 'Owner',
      );
      final members = [
        GroupMemberModel(
          memberId: 'm-1',
          userId: 'u-1',
          displayName: 'Alice Owner',
          publicCode: 'ALICE1',
          role: 'Owner',
        ),
        GroupMemberModel(
          memberId: 'm-2',
          userId: 'u-2',
          displayName: 'Bob Member',
          publicCode: 'BOB002',
          role: 'Member',
        ),
      ];
      final requests = [
        GroupJoinRequestModel(
          id: 'req-1',
          groupId: 'g-1',
          userId: 'u-3',
          displayName: 'Carol Applicant',
          publicCode: 'CAROL3',
          message: 'Please let me join!',
          status: 'Pending',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            groupMembersProvider('g-1').overrideWith((ref) async => members),
            groupJoinRequestsProvider('g-1')
                .overrideWith((ref) async => requests),
          ],
          child: MaterialApp(home: GroupMembersScreen(group: group)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alice Owner'), findsOneWidget);
      expect(find.text('Bob Member'), findsOneWidget);

      await tester.tap(find.text('Join Requests'));
      await tester.pumpAndSettle();
      expect(find.text('Carol Applicant'), findsOneWidget);
    });
  });
}
