import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../data/models/study_group_models.dart';
import '../providers/friends_providers.dart';
import '../providers/study_groups_providers.dart';

class GroupMembersScreen extends ConsumerWidget {
  final StudyGroupSummaryModel group;

  const GroupMembersScreen({super.key, required this.group});

  Future<void> _showInviteFriendDialog(BuildContext context, WidgetRef ref) async {
    final friends = await ref.read(friendsListProvider.future);
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Invite Friend to Group',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (friends.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Add friends first to invite them.',
                    style: TextStyle(color: Colors.white60),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: friends.length,
                  itemBuilder: (_, idx) {
                    final f = friends[idx];
                    return ListTile(
                      title: Text(f.displayName,
                          style: const TextStyle(color: Colors.white)),
                      subtitle: Text('ID: ${f.publicCode}',
                          style: const TextStyle(color: Colors.white54)),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.focusPurple),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          try {
                            await ref
                                .read(studyGroupsRepositoryProvider)
                                .inviteFriend(group.id, f.userId);
                            ref.invalidate(
                                groupPendingInvitationsProvider(group.id));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Invited ${f.displayName}!'),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    e.toString().replaceFirst('Exception: ', ''),
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: const Text('Invite',
                            style: TextStyle(color: Colors.white)),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(groupMembersProvider(group.id));
    final requestsAsync = group.isAdminOrOwner
        ? ref.watch(groupJoinRequestsProvider(group.id))
        : null;

    return DefaultTabController(
      length: group.isAdminOrOwner ? 2 : 1,
      child: Scaffold(
        backgroundColor: AppTheme.midnightBase,
        appBar: AppBar(
          title: Text('${group.name} • Members'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            if (group.isAdminOrOwner)
              IconButton(
                icon: const Icon(Icons.person_add, color: AppTheme.growthTeal),
                tooltip: 'Invite Friend',
                onPressed: () => _showInviteFriendDialog(context, ref),
              ),
          ],
          bottom: group.isAdminOrOwner
              ? const TabBar(
                  indicatorColor: AppTheme.focusPurple,
                  tabs: [
                    Tab(text: 'Members'),
                    Tab(text: 'Join Requests'),
                  ],
                )
              : null,
        ),
        body: TabBarView(
          children: [
            membersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text('Error: $err',
                    style: const TextStyle(color: Colors.white70)),
              ),
              data: (members) => ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: members.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final m = members[idx];
                  return ListTile(
                    tileColor: AppTheme.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    title: Text(m.displayName,
                        style: const TextStyle(color: Colors.white)),
                    subtitle: Text(
                      '${m.role} • Lvl ${m.level}',
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    trailing: (group.isAdminOrOwner && m.role != 'Owner')
                        ? PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert,
                                color: Colors.white54),
                            color: AppTheme.surfaceCard,
                            onSelected: (action) async {
                              final repo =
                                  ref.read(studyGroupsRepositoryProvider);
                              if (action == 'promote') {
                                await repo.updateMemberRole(
                                    group.id, m.userId, 'Admin');
                              } else if (action == 'demote') {
                                await repo.updateMemberRole(
                                    group.id, m.userId, 'Member');
                              } else if (action == 'transfer') {
                                await repo.transferOwnership(
                                    group.id, m.userId);
                              } else if (action == 'remove') {
                                await repo.removeMember(group.id, m.userId);
                              }
                              ref.invalidate(groupMembersProvider(group.id));
                              ref.invalidate(
                                  studyGroupDetailsProvider(group.id));
                            },
                            itemBuilder: (_) => [
                              if (group.isOwner && m.role == 'Member')
                                const PopupMenuItem(
                                  value: 'promote',
                                  child: Text('Promote to Admin',
                                      style: TextStyle(color: Colors.white)),
                                ),
                              if (group.isOwner && m.role == 'Admin')
                                const PopupMenuItem(
                                  value: 'demote',
                                  child: Text('Demote to Member',
                                      style: TextStyle(color: Colors.white)),
                                ),
                              if (group.isOwner)
                                const PopupMenuItem(
                                  value: 'transfer',
                                  child: Text('Transfer Ownership',
                                      style: TextStyle(
                                          color: AppTheme.streakAmber)),
                                ),
                              const PopupMenuItem(
                                value: 'remove',
                                child: Text('Remove',
                                    style: TextStyle(color: AppTheme.alertRed)),
                              ),
                            ],
                          )
                        : null,
                  );
                },
              ),
            ),
            if (requestsAsync != null)
              requestsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Text('Error: $err',
                      style: const TextStyle(color: Colors.white70)),
                ),
                data: (requests) {
                  if (requests.isEmpty) {
                    return const Center(
                      child: Text(
                        'No pending join requests.',
                        style: TextStyle(color: Colors.white60),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: requests.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final r = requests[idx];
                      return ListTile(
                        tileColor: AppTheme.surfaceCard,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        title: Text(r.displayName,
                            style: const TextStyle(color: Colors.white)),
                        subtitle: Text(
                          r.message ?? 'ID: ${r.publicCode}',
                          style: const TextStyle(color: Colors.white54),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.check_circle,
                                  color: AppTheme.growthTeal),
                              onPressed: () async {
                                await ref
                                    .read(studyGroupsRepositoryProvider)
                                    .approveJoinRequest(r.id);
                                ref.invalidate(
                                    groupJoinRequestsProvider(group.id));
                                ref.invalidate(groupMembersProvider(group.id));
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.cancel,
                                  color: AppTheme.alertRed),
                              onPressed: () async {
                                await ref
                                    .read(studyGroupsRepositoryProvider)
                                    .rejectJoinRequest(r.id);
                                ref.invalidate(
                                    groupJoinRequestsProvider(group.id));
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
