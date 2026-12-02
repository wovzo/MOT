import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../providers/study_groups_providers.dart';
import 'create_group_screen.dart';
import 'discover_groups_screen.dart';
import 'discover_users_screen.dart';
import 'friends_hub_screen.dart';
import 'group_details_screen.dart';
import 'group_invitations_screen.dart';

class SocialHubScreen extends ConsumerWidget {
  const SocialHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myGroupsAsync = ref.watch(myStudyGroupsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Social & Study Groups'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.mail_outline, color: AppTheme.streakAmber),
            tooltip: 'Group Invitations',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GroupInvitationsScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.people_outline, color: AppTheme.growthTeal),
            tooltip: 'Friends & Requests',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FriendsHubScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.focusPurple,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New Group', style: TextStyle(color: Colors.white)),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateStudyGroupScreen()),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ActionChip(
                avatar: const Icon(Icons.explore, color: AppTheme.growthTeal),
                label: const Text('Discover Groups',
                    style: TextStyle(color: Colors.white)),
                backgroundColor: AppTheme.surfaceCard,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DiscoverStudyGroupsScreen(
                      onOpenGroup: (g) => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GroupDetailsScreen(group: g),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              ActionChip(
                avatar:
                    const Icon(Icons.person_search, color: AppTheme.focusPurple),
                label: const Text('Find Friends',
                    style: TextStyle(color: Colors.white)),
                backgroundColor: AppTheme.surfaceCard,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DiscoverUsersScreen()),
                ),
              ),
              ActionChip(
                avatar: const Icon(Icons.group, color: AppTheme.streakAmber),
                label: const Text('Friends Hub',
                    style: TextStyle(color: Colors.white)),
                backgroundColor: AppTheme.surfaceCard,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FriendsHubScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'My Study Groups',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          myGroupsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => Text(
              'Failed to load your groups: $err',
              style: const TextStyle(color: Colors.white70),
            ),
            data: (groups) {
              if (groups.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text(
                    'You have not joined any study groups yet.\nDiscover public groups or create your own!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white60),
                  ),
                );
              }
              return Column(
                children: groups
                    .map(
                      (g) => Card(
                        color: AppTheme.surfaceCard,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.focusPurple,
                            child: Text(
                              g.name.isNotEmpty
                                  ? g.name[0].toUpperCase()
                                  : 'G',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          title: Text(
                            g.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${g.visibility} • ${g.memberCount}/${g.maxMembers} members • ${g.myRole ?? 'Member'}',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            color: Colors.white54,
                          ),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => GroupDetailsScreen(group: g),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
