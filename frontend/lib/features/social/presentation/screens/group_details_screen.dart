import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../classroom/presentation/screens/virtual_classroom_screen.dart';
import '../../data/models/study_group_models.dart';
import '../providers/study_groups_providers.dart';
import 'group_activity_screen.dart';
import 'group_leaderboard_screen.dart';
import 'group_members_screen.dart';

class GroupDetailsScreen extends ConsumerWidget {
  final StudyGroupSummaryModel group;

  const GroupDetailsScreen({super.key, required this.group});

  Future<void> _enterStudyRoom(
    BuildContext context,
    WidgetRef ref,
    StudyGroupSummaryModel current,
  ) async {
    try {
      final roomCode = await ref
          .read(studyGroupsRepositoryProvider)
          .joinGroupStudyRoom(current.id);
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VirtualClassroomScreen(
              roomName: roomCode.isNotEmpty
                  ? roomCode
                  : current.classroomRoomCode,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailsAsync = ref.watch(studyGroupDetailsProvider(group.id));
    final current = detailsAsync.valueOrNull ?? group;
    final presenceAsync = current.isMember
        ? ref.watch(groupPresenceProvider(current.id))
        : null;

    final onlineCount = presenceAsync?.valueOrNull?.values
            .where((p) => p.isOnline)
            .length ??
        0;

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: Text(current.name),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final headerCard = Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppTheme.focusPurple.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(label: Text(current.visibility)),
                    Chip(
                      label: Text(
                        '${current.memberCount}/${current.maxMembers} members',
                      ),
                    ),
                    if (current.isMember)
                      Chip(
                        avatar: const Icon(
                          Icons.circle,
                          size: 10,
                          color: AppTheme.growthTeal,
                        ),
                        label: Text('$onlineCount online'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  current.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (current.description != null &&
                    current.description!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      current.description!,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                const SizedBox(height: 16),
                if (current.isMember)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.growthTeal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                    ),
                    icon: const Icon(Icons.video_camera_front,
                        color: Colors.black),
                    label: const Text(
                      'Enter Group Study Room',
                      style: TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () => _enterStudyRoom(context, ref, current),
                  ),
              ],
            ),
          );

          final navCards = Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _actionTile(
                context,
                icon: Icons.people,
                title: 'Members & Invites',
                subtitle: 'View members, roles & requests',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GroupMembersScreen(group: current),
                  ),
                ),
              ),
              _actionTile(
                context,
                icon: Icons.bolt,
                title: 'Group Activity',
                subtitle: 'Recent milestones & sessions',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GroupActivityScreen(
                      groupId: current.id,
                      groupName: current.name,
                    ),
                  ),
                ),
              ),
              _actionTile(
                context,
                icon: Icons.leaderboard,
                title: 'Leaderboard',
                subtitle: 'Weekly & monthly focus rankings',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => GroupLeaderboardScreen(
                      groupId: current.id,
                      groupName: current.name,
                    ),
                  ),
                ),
              ),
            ],
          );

          if (isWide) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: headerCard),
                  const SizedBox(width: 20),
                  Expanded(flex: 5, child: navCards),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              headerCard,
              const SizedBox(height: 16),
              navCards,
            ],
          );
        },
      ),
    );
  }

  Widget _actionTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 240,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.focusPurple, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
