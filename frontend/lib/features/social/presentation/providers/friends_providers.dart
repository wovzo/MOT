import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../planner/presentation/providers/planner_providers.dart';
import '../../data/models/social_user_models.dart';
import '../../data/repositories/friends_repository.dart';

final friendsRepositoryProvider = Provider<FriendsRepository>((ref) {
  return FriendsRepository(
    ref.watch(networkClientProvider),
    ref.watch(plannerLocalStoreProvider),
  );
});

final friendsSearchQueryProvider = StateProvider<String>((ref) => '');

final friendsListProvider =
    FutureProvider.autoDispose<List<FriendModel>>((ref) async {
  final search = ref.watch(friendsSearchQueryProvider);
  return ref.watch(friendsRepositoryProvider).getFriends(search: search);
});

final incomingFriendRequestsProvider =
    FutureProvider.autoDispose<List<FriendRequestModel>>((ref) async {
  return ref.watch(friendsRepositoryProvider).getIncomingRequests();
});

final outgoingFriendRequestsProvider =
    FutureProvider.autoDispose<List<FriendRequestModel>>((ref) async {
  return ref.watch(friendsRepositoryProvider).getOutgoingRequests();
});

final blockedUsersProvider =
    FutureProvider.autoDispose<List<PublicUserModel>>((ref) async {
  return ref.watch(friendsRepositoryProvider).getBlockedUsers();
});

final discoverQueryProvider = StateProvider<String>((ref) => '');
final discoverPageProvider = StateProvider<int>((ref) => 1);

final discoverUsersProvider =
    FutureProvider.autoDispose<PagedUsersModel>((ref) async {
  final query = ref.watch(discoverQueryProvider);
  final page = ref.watch(discoverPageProvider);
  return ref.watch(friendsRepositoryProvider).discoverUsers(
        query: query,
        page: page,
        pageSize: 20,
      );
});
