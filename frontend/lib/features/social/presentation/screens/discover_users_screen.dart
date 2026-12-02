import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../data/models/social_user_models.dart';
import '../providers/friends_providers.dart';
import 'user_profile_preview_screen.dart';

class DiscoverUsersScreen extends ConsumerStatefulWidget {
  const DiscoverUsersScreen({super.key});

  @override
  ConsumerState<DiscoverUsersScreen> createState() =>
      _DiscoverUsersScreenState();
}

class _DiscoverUsersScreenState extends ConsumerState<DiscoverUsersScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController =
        TextEditingController(text: ref.read(discoverQueryProvider));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildRelationshipAction(PublicUserModel user) {
    switch (user.relationshipStatus) {
      case 'Friends':
        return const Chip(
          label: Text('Friends', style: TextStyle(fontSize: 11)),
          backgroundColor: Colors.white12,
        );
      case 'RequestSent':
        return TextButton(
          onPressed: user.friendshipId == null
              ? null
              : () async {
                  await ref
                      .read(friendsRepositoryProvider)
                      .cancelRequest(user.friendshipId!);
                  ref.invalidate(discoverUsersProvider);
                  ref.invalidate(outgoingFriendRequestsProvider);
                },
          child: const Text('Pending'),
        );
      case 'RequestReceived':
        return ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.growthTeal),
          onPressed: user.friendshipId == null
              ? null
              : () async {
                  await ref
                      .read(friendsRepositoryProvider)
                      .acceptRequest(user.friendshipId!);
                  ref.invalidate(discoverUsersProvider);
                  ref.invalidate(friendsListProvider);
                  ref.invalidate(incomingFriendRequestsProvider);
                },
          child: const Text('Accept', style: TextStyle(color: Colors.black)),
        );
      default:
        return ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.focusPurple),
          icon: const Icon(Icons.person_add, size: 16, color: Colors.white),
          label: const Text('Add', style: TextStyle(color: Colors.white)),
          onPressed: () async {
            await ref
                .read(friendsRepositoryProvider)
                .sendFriendRequest(user.userId);
            ref.invalidate(discoverUsersProvider);
            ref.invalidate(outgoingFriendRequestsProvider);
          },
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pagedAsync = ref.watch(discoverUsersProvider);
    final currentPage = ref.watch(discoverPageProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Discover Scholars'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              key: const Key('discoverUsersSearchField'),
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search by display name or public ID...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54),
                  onPressed: () {
                    _searchController.clear();
                    ref.read(discoverQueryProvider.notifier).state = '';
                    ref.read(discoverPageProvider.notifier).state = 1;
                  },
                ),
                filled: true,
                fillColor: AppTheme.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (val) {
                ref.read(discoverQueryProvider.notifier).state = val.trim();
                ref.read(discoverPageProvider.notifier).state = 1;
              },
            ),
          ),
          Expanded(
            child: pagedAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Failed to search users: $err',
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => ref.invalidate(discoverUsersProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
              data: (paged) {
                if (paged.items.isEmpty) {
                  return const Center(
                    child: Text(
                      'No scholars found matching your search.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  );
                }

                return Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: paged.items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final u = paged.items[idx];
                          return ListTile(
                            tileColor: AppTheme.surfaceCard,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: AppTheme.focusPurple,
                              child: Text(
                                u.displayName.isNotEmpty
                                    ? u.displayName[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            title: Text(
                              u.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'ID: ${u.publicCode} • Lvl ${u.level} • ${u.currentStreak}d streak',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            trailing: _buildRelationshipAction(u),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    UserProfilePreviewScreen(user: u),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (currentPage > 1 || paged.hasMore)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton(
                              onPressed: currentPage > 1
                                  ? () => ref
                                      .read(discoverPageProvider.notifier)
                                      .state = currentPage - 1
                                  : null,
                              child: const Text('Previous'),
                            ),
                            Text(
                              'Page $currentPage',
                              style: const TextStyle(color: Colors.white70),
                            ),
                            TextButton(
                              onPressed: paged.hasMore
                                  ? () => ref
                                      .read(discoverPageProvider.notifier)
                                      .state = currentPage + 1
                                  : null,
                              child: const Text('Next'),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
