import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../providers/study_groups_providers.dart';

class GroupInvitationsScreen extends ConsumerWidget {
  const GroupInvitationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myGroupInvitationsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Group Invitations'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Failed to load invitations: $err',
            style: const TextStyle(color: Colors.white70),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text(
                'No pending study group invitations.',
                style: TextStyle(color: Colors.white60),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final inv = items[idx];
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            inv.groupName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Invited by ${inv.inviterName} • ${inv.visibility}',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.check_circle,
                          color: AppTheme.growthTeal),
                      tooltip: 'Accept',
                      onPressed: () async {
                        await ref
                            .read(studyGroupsRepositoryProvider)
                            .acceptInvitation(inv.id);
                        ref.invalidate(myGroupInvitationsProvider);
                        ref.invalidate(myStudyGroupsProvider);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.cancel, color: AppTheme.alertRed),
                      tooltip: 'Reject',
                      onPressed: () async {
                        await ref
                            .read(studyGroupsRepositoryProvider)
                            .rejectInvitation(inv.id);
                        ref.invalidate(myGroupInvitationsProvider);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
