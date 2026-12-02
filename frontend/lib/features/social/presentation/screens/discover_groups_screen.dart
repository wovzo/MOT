import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../data/models/study_group_models.dart';
import '../providers/study_groups_providers.dart';
import 'create_group_screen.dart';

class DiscoverStudyGroupsScreen extends ConsumerStatefulWidget {
  final void Function(StudyGroupSummaryModel group)? onOpenGroup;

  const DiscoverStudyGroupsScreen({super.key, this.onOpenGroup});

  @override
  ConsumerState<DiscoverStudyGroupsScreen> createState() =>
      _DiscoverStudyGroupsScreenState();
}

class _DiscoverStudyGroupsScreenState
    extends ConsumerState<DiscoverStudyGroupsScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleJoin(StudyGroupSummaryModel group) async {
    try {
      final outcome =
          await ref.read(studyGroupsRepositoryProvider).joinPublicGroup(group.id);
      ref.invalidate(discoverPublicGroupsProvider);
      ref.invalidate(myStudyGroupsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              outcome == 'Joined'
                  ? 'Joined ${group.name}!'
                  : 'Join request sent to ${group.name}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(discoverPublicGroupsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Discover Study Groups'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.focusPurple,
        icon: const Icon(Icons.group_add, color: Colors.white),
        label: const Text('Create Group', style: TextStyle(color: Colors.white)),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateStudyGroupScreen()),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              key: const Key('discoverGroupsSearchField'),
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search public groups by name or topic...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                filled: true,
                fillColor: AppTheme.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (val) {
                ref.read(groupDiscoverQueryProvider.notifier).state = val.trim();
                ref.read(groupDiscoverPageProvider.notifier).state = 1;
              },
            ),
          ),
          Expanded(
            child: groupsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Failed to load groups: $err',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              data: (paged) {
                if (paged.items.isEmpty) {
                  return const Center(
                    child: Text(
                      'No public study groups found.\nCreate one to get started!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60),
                    ),
                  );
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxis = constraints.maxWidth >= 900 ? 2 : 1;
                    if (crossAxis == 1) {
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                        itemCount: paged.items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, idx) => _groupCard(paged.items[idx]),
                      );
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        mainAxisExtent: 175,
                      ),
                      itemCount: paged.items.length,
                      itemBuilder: (_, idx) => _groupCard(paged.items[idx]),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupCard(StudyGroupSummaryModel group) {
    return InkWell(
      onTap: widget.onOpenGroup != null ? () => widget.onOpenGroup!(group) : null,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Chip(
                  label: Text(
                    group.joinPolicy == 'Open' ? 'Open' : 'Approval',
                    style: const TextStyle(fontSize: 11),
                  ),
                  backgroundColor: Colors.white10,
                ),
              ],
            ),
            if (group.description != null && group.description!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  group.description!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${group.memberCount}/${group.maxMembers} members${group.subjectCategory != null ? ' • ${group.subjectCategory}' : ''}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                if (group.isMember)
                  const Text(
                    'Member',
                    style: TextStyle(
                      color: AppTheme.growthTeal,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                else if (group.myMembershipStatus == 'PendingRequest')
                  const Text(
                    'Requested',
                    style: TextStyle(
                      color: AppTheme.streakAmber,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                else
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.focusPurple,
                    ),
                    onPressed: () => _handleJoin(group),
                    child: Text(
                      group.joinPolicy == 'Open' ? 'Join' : 'Request',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
