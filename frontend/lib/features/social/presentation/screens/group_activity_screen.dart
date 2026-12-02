import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../providers/study_groups_providers.dart';

class GroupActivityScreen extends ConsumerWidget {
  final String groupId;
  final String groupName;

  const GroupActivityScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(groupActivityProvider(groupId));

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: Text('$groupName • Activity'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: activityAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text('Error loading activity: $err',
              style: const TextStyle(color: Colors.white70)),
        ),
        data: (events) {
          if (events.isEmpty) {
            return const Center(
              child: Text(
                'No group activity yet.',
                style: TextStyle(color: Colors.white60),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: events.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final ev = events[idx];
              return ListTile(
                tileColor: AppTheme.surfaceCard,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const CircleAvatar(
                  backgroundColor: Colors.white10,
                  child: Icon(Icons.bolt, color: AppTheme.growthTeal),
                ),
                title: Text(ev.summary,
                    style: const TextStyle(color: Colors.white)),
                subtitle: Text(
                  '${ev.eventType} • ${ev.createdAt.toLocal().toString().substring(0, 16)}',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
