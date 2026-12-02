import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../planner/presentation/providers/planner_providers.dart';
import '../../data/models/social_user_models.dart';
import '../../data/models/study_group_models.dart';
import '../../data/repositories/study_groups_repository.dart';

final studyGroupsRepositoryProvider = Provider<StudyGroupsRepository>((ref) {
  return StudyGroupsRepository(
    ref.watch(networkClientProvider),
    ref.watch(plannerLocalStoreProvider),
  );
});

final groupDiscoverQueryProvider = StateProvider<String>((ref) => '');
final groupDiscoverCategoryProvider = StateProvider<String?>((ref) => null);
final groupDiscoverPageProvider = StateProvider<int>((ref) => 1);

final discoverPublicGroupsProvider =
    FutureProvider.autoDispose<PagedStudyGroupsModel>((ref) async {
  final query = ref.watch(groupDiscoverQueryProvider);
  final category = ref.watch(groupDiscoverCategoryProvider);
  final page = ref.watch(groupDiscoverPageProvider);
  return ref.watch(studyGroupsRepositoryProvider).discoverPublicGroups(
        query: query,
        subjectCategory: category,
        page: page,
        pageSize: 20,
      );
});

final myStudyGroupsProvider =
    FutureProvider.autoDispose<List<StudyGroupSummaryModel>>((ref) async {
  return ref.watch(studyGroupsRepositoryProvider).getMyGroups();
});

final studyGroupDetailsProvider =
    FutureProvider.autoDispose.family<StudyGroupSummaryModel, String>(
  (ref, groupId) async {
    return ref.watch(studyGroupsRepositoryProvider).getGroupDetails(groupId);
  },
);

final myGroupInvitationsProvider =
    FutureProvider.autoDispose<List<GroupInvitationModel>>((ref) async {
  return ref.watch(studyGroupsRepositoryProvider).getMyInvitations();
});

final groupMembersProvider =
    FutureProvider.autoDispose.family<List<GroupMemberModel>, String>(
  (ref, groupId) async {
    return ref.watch(studyGroupsRepositoryProvider).getMembers(groupId);
  },
);

final groupJoinRequestsProvider =
    FutureProvider.autoDispose.family<List<GroupJoinRequestModel>, String>(
  (ref, groupId) async {
    return ref.watch(studyGroupsRepositoryProvider).getJoinRequests(groupId);
  },
);

final groupPendingInvitationsProvider =
    FutureProvider.autoDispose.family<List<GroupInvitationModel>, String>(
  (ref, groupId) async {
    return ref.watch(studyGroupsRepositoryProvider).getGroupInvitations(groupId);
  },
);

final groupPresenceProvider =
    FutureProvider.autoDispose.family<Map<String, UserPresenceModel>, String>(
  (ref, groupId) async {
    return ref.watch(studyGroupsRepositoryProvider).getGroupPresence(groupId);
  },
);

final groupActivityProvider =
    FutureProvider.autoDispose.family<List<GroupActivityEventModel>, String>(
  (ref, groupId) async {
    return ref.watch(studyGroupsRepositoryProvider).getGroupActivity(groupId);
  },
);

final groupStatsProvider = FutureProvider.autoDispose
    .family<GroupStatsModel, ({String groupId, String period})>(
  (ref, args) async {
    return ref
        .watch(studyGroupsRepositoryProvider)
        .getGroupStats(args.groupId, period: args.period);
  },
);
