import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../data/models/social_user_models.dart';
import '../providers/friends_providers.dart';
import 'discover_users_screen.dart';
import 'user_profile_preview_screen.dart';

class FriendsHubScreen extends ConsumerWidget {
  const FriendsHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        backgroundColor: AppTheme.midnightBase,
        appBar: AppBar(
          title: const Text('Friends & Connections'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.person_search, color: AppTheme.growthTeal),
              tooltip: 'Discover Scholars',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DiscoverUsersScreen()),
              ),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            indicatorColor: AppTheme.focusPurple,
            tabs: [
              Tab(text: 'Friends'),
              Tab(text: 'Incoming'),
              Tab(text: 'Sent'),
              Tab(text: 'Blocked'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppTheme.focusPurple,
          icon: const Icon(Icons.person_add, color: Colors.white),
          label: const Text('Find Friends', style: TextStyle(color: Colors.white)),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const DiscoverUsersScreen()),
          ),
        ),
        body: TabBarView(
          children: [
            _FriendsListTab(),
            _IncomingRequestsTab(),
            _OutgoingRequestsTab(),
            _BlockedUsersTab(),
          ],
        ),
      ),
    );
  }
}

class _FriendsListTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friendsAsync = ref.watch(friendsListProvider);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search friends...',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon: const Icon(Icons.search, color: Colors.white54),
              filled: true,
              fillColor: AppTheme.surfaceCard,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            onChanged: (val) =>
                ref.read(friendsSearchQueryProvider.notifier).state = val,
          ),
        ),
        Expanded(
          child: friendsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Center(
              child: Text(
                'Failed to load friends: $err',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            data: (friends) {
              if (friends.isEmpty) {
                return const Center(
                  child: Text(
                    'No friends yet. Tap Find Friends to connect!',
                    style: TextStyle(color: Colors.white60),
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                itemCount: friends.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final f = friends[idx];
                  return ListTile(
                    tileColor: AppTheme.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: CircleAvatar(
                      backgroundColor: AppTheme.focusPurple,
                      child: Text(
                        f.displayName.isNotEmpty
                            ? f.displayName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                    title: Text(
                      f.displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Lvl ${f.level} • ${f.xp} XP • ${f.currentStreak}d streak',
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.person_remove,
                          color: AppTheme.alertRed),
                      tooltip: 'Remove Friend',
                      onPressed: () async {
                        await ref
                            .read(friendsRepositoryProvider)
                            .removeFriend(f.userId);
                        ref.invalidate(friendsListProvider);
                      },
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => UserProfilePreviewScreen(
                          user: PublicUserModel(
                            userId: f.userId,
                            displayName: f.displayName,
                            publicCode: f.publicCode,
                            level: f.level,
                            xp: f.xp,
                            currentStreak: f.currentStreak,
                            relationshipStatus: 'Friends',
                            friendshipId: f.friendshipId,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _IncomingRequestsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(incomingFriendRequestsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text('Error: $err', style: const TextStyle(color: Colors.white70)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const Center(
            child: Text(
              'No incoming friend requests.',
              style: TextStyle(color: Colors.white60),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, idx) {
            final req = items[idx];
            return ListTile(
              tileColor: AppTheme.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              title: Text(
                req.displayName,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                'ID: ${req.publicCode} • Lvl ${req.level}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.check_circle,
                        color: AppTheme.growthTeal),
                    onPressed: () async {
                      await ref
                          .read(friendsRepositoryProvider)
                          .acceptRequest(req.friendshipId);
                      ref.invalidate(incomingFriendRequestsProvider);
                      ref.invalidate(friendsListProvider);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.cancel, color: AppTheme.alertRed),
                    onPressed: () async {
                      await ref
                          .read(friendsRepositoryProvider)
                          .rejectRequest(req.friendshipId);
                      ref.invalidate(incomingFriendRequestsProvider);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _OutgoingRequestsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(outgoingFriendRequestsProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text('Error: $err', style: const TextStyle(color: Colors.white70)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const Center(
            child: Text(
              'No sent friend requests.',
              style: TextStyle(color: Colors.white60),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, idx) {
            final req = items[idx];
            return ListTile(
              tileColor: AppTheme.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              title: Text(
                req.displayName,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                'ID: ${req.publicCode} • Pending',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              trailing: TextButton(
                onPressed: () async {
                  await ref
                      .read(friendsRepositoryProvider)
                      .cancelRequest(req.friendshipId);
                  ref.invalidate(outgoingFriendRequestsProvider);
                },
                child: const Text('Cancel'),
              ),
            );
          },
        );
      },
    );
  }
}

class _BlockedUsersTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(blockedUsersProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(
        child: Text('Error: $err', style: const TextStyle(color: Colors.white70)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const Center(
            child: Text(
              'No blocked users.',
              style: TextStyle(color: Colors.white60),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, idx) {
            final u = items[idx];
            return ListTile(
              tileColor: AppTheme.surfaceCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              title: Text(
                u.displayName,
                style: const TextStyle(color: Colors.white),
              ),
              subtitle: Text(
                'ID: ${u.publicCode}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              trailing: TextButton(
                onPressed: () async {
                  await ref
                      .read(friendsRepositoryProvider)
                      .unblockUser(u.userId);
                  ref.invalidate(blockedUsersProvider);
                },
                child: const Text('Unblock'),
              ),
            );
          },
        );
      },
    );
  }
}
