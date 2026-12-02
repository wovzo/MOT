import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../providers/study_groups_providers.dart';

class GroupLeaderboardScreen extends ConsumerStatefulWidget {
  final String groupId;
  final String groupName;

  const GroupLeaderboardScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  ConsumerState<GroupLeaderboardScreen> createState() =>
      _GroupLeaderboardScreenState();
}

class _GroupLeaderboardScreenState
    extends ConsumerState<GroupLeaderboardScreen> {
  String _period = 'Weekly';

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(
      groupStatsProvider((groupId: widget.groupId, period: _period)),
    );

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: Text('${widget.groupName} • Leaderboard'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Weekly', label: Text('Weekly (7D)')),
                ButtonSegment(value: 'Monthly', label: Text('Monthly (30D)')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
          ),
          Expanded(
            child: statsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Failed to load leaderboard: $err',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              data: (stats) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.focusPurple.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _summaryMetric(
                          'Group Focus',
                          '${stats.totalGroupMinutes} min',
                          AppTheme.growthTeal,
                        ),
                        _summaryMetric(
                          'Completed Sessions',
                          '${stats.totalSessions}',
                          AppTheme.streakAmber,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (stats.leaderboard.isEmpty)
                    const Center(
                      child: Text(
                        'No study sessions recorded in this period yet.',
                        style: TextStyle(color: Colors.white60),
                      ),
                    )
                  else
                    ...stats.leaderboard.map((entry) {
                      final isTop3 = entry.rank <= 3;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceCard,
                          borderRadius: BorderRadius.circular(14),
                          border: isTop3
                              ? Border.all(
                                  color: AppTheme.streakAmber
                                      .withValues(alpha: 0.4),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: isTop3
                                  ? AppTheme.streakAmber
                                  : Colors.white12,
                              child: Text(
                                '#${entry.rank}',
                                style: TextStyle(
                                  color: isTop3 ? Colors.black : Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.displayName,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${entry.sessionCount} sessions',
                                    style: const TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${entry.totalMinutes} min',
                              style: const TextStyle(
                                color: AppTheme.growthTeal,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryMetric(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
      ],
    );
  }
}
