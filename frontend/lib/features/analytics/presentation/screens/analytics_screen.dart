import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../data/models/analytics_summary.dart';
import '../../data/models/daily_analytics.dart';
import '../providers/analytics_providers.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(analyticsSummaryProvider);
    final dailyAsync = ref.watch(dailyAnalyticsProvider);
    final weeklyAsync = ref.watch(weeklyAnalyticsProvider);
    final subjectsAsync = ref.watch(analyticsSubjectTotalsProvider);
    final rangeDays = ref.watch(analyticsRangeDaysProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text(
          'Study Analytics',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: 'Refresh Analytics',
            onPressed: () {
              ref.invalidate(analyticsSummaryProvider);
              ref.invalidate(dailyAnalyticsProvider);
              ref.invalidate(weeklyAnalyticsProvider);
              ref.invalidate(analyticsSubjectTotalsProvider);
            },
          ),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.focusPurple),
        ),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.analytics_outlined,
                    size: 48, color: Colors.redAccent),
                const SizedBox(height: 12),
                const Text(
                  'Failed to load analytics',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  error.toString().replaceFirst('Exception: ', ''),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    ref.invalidate(analyticsSummaryProvider);
                    ref.invalidate(dailyAnalyticsProvider);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (summary) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 760;
              return RefreshIndicator(
                color: AppTheme.focusPurple,
                onRefresh: () async {
                  ref.invalidate(analyticsSummaryProvider);
                  ref.invalidate(dailyAnalyticsProvider);
                  ref.invalidate(weeklyAnalyticsProvider);
                  ref.invalidate(analyticsSubjectTotalsProvider);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildRangeSelector(ref, rangeDays),
                          const SizedBox(height: 16),
                          _buildKpiGrid(summary, isWide),
                          const SizedBox(height: 16),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: _buildDailyChartCard(
                                      dailyAsync, rangeDays),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 2,
                                  child: _buildSubjectDistributionCard(
                                      subjectsAsync),
                                ),
                              ],
                            )
                          else ...[
                            _buildDailyChartCard(dailyAsync, rangeDays),
                            const SizedBox(height: 16),
                            _buildSubjectDistributionCard(subjectsAsync),
                          ],
                          const SizedBox(height: 16),
                          _buildProductivityBreakdownCard(summary, weeklyAsync),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildRangeSelector(WidgetRef ref, int currentDays) {
    return Row(
      children: [
        const Text(
          'Range:',
          style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 12),
        for (final days in [7, 14, 30]) ...[
          ChoiceChip(
            label: Text('${days}D'),
            selected: currentDays == days,
            onSelected: (selected) {
              if (selected) {
                ref.read(analyticsRangeDaysProvider.notifier).state = days;
              }
            },
            selectedColor: AppTheme.focusPurple,
            backgroundColor: Colors.white12,
            labelStyle: TextStyle(
              color: currentDays == days ? Colors.white : Colors.white60,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ],
    );
  }

  Widget _buildKpiGrid(FocusAnalyticsSummary summary, bool isWide) {
    final cards = [
      _kpiTile(
        'Total Focus',
        _formatMinutes(summary.totalFocusMinutes),
        '${summary.completedSessionsCount}/${summary.totalSessionsCount} sessions',
        Icons.timer_outlined,
        AppTheme.focusPurple,
      ),
      _kpiTile(
        'Today',
        _formatMinutes(summary.todayFocusMinutes),
        'This week: ${_formatMinutes(summary.thisWeekFocusMinutes)}',
        Icons.today_outlined,
        AppTheme.growthTeal,
      ),
      _kpiTile(
        'Avg Session',
        '${summary.averageSessionMinutes.toStringAsFixed(1)} min',
        'Active habit streaks: ${summary.habits.activeStreaksCount}',
        Icons.insights_outlined,
        AppTheme.streakAmber,
      ),
      _kpiTile(
        'Task Completion',
        '${summary.tasks.completionRatePercentage.toStringAsFixed(0)}%',
        '${summary.tasks.completedTasks}/${summary.tasks.totalTasks} tasks done',
        Icons.check_circle_outline,
        const Color(0xFF74B9FF),
      ),
    ];

    return GridView.count(
      crossAxisCount: isWide ? 4 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: isWide ? 1.65 : 1.35,
      children: cards,
    );
  }

  Widget _kpiTile(
    String title,
    String value,
    String subtitle,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildDailyChartCard(
      AsyncValue<DailyAnalytics> dailyAsync, int rangeDays) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daily Study Time (Last $rangeDays Days)',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          dailyAsync.when(
            loading: () => const SizedBox(
              height: 150,
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.focusPurple),
              ),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Could not load daily breakdown: $e',
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
            data: (daily) {
              if (daily.dailyBreakdown.isEmpty ||
                  daily.totalFocusMinutes == 0) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'No study sessions recorded in this date range yet.',
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ),
                );
              }

              final maxMins = max(
                1,
                daily.dailyBreakdown
                    .map((d) => d.focusMinutes)
                    .reduce((a, b) => max(a, b)),
              );
              final visiblePoints = daily.dailyBreakdown.length > 14
                  ? daily.dailyBreakdown
                      .sublist(daily.dailyBreakdown.length - 14)
                  : daily.dailyBreakdown;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total: ${_formatMinutes(daily.totalFocusMinutes)} • ${daily.totalCompletedSessions} sessions',
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 140,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: visiblePoints.map((pt) {
                        final ratio = pt.focusMinutes / maxMins;
                        final label = pt.date.length >= 10
                            ? pt.date.substring(5, 10)
                            : pt.date;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (pt.focusMinutes > 0)
                                  Text(
                                    '${pt.focusMinutes}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 9,
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Flexible(
                                  child: FractionallySizedBox(
                                    heightFactor: max(0.06, ratio),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: pt.focusMinutes > 0
                                            ? AppTheme.growthTeal
                                            : Colors.white12,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  label,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 9,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectDistributionCard(
      AsyncValue<List<SubjectStudyTotal>> subjectsAsync) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Subject Distribution',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          subjectsAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(color: AppTheme.focusPurple),
              ),
            ),
            error: (_, __) => const Text(
              'Subject totals unavailable offline.',
              style: TextStyle(color: Colors.white54, fontSize: 12),
            ),
            data: (totals) {
              if (totals.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    'Complete a study session to see subject breakdown.',
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                );
              }
              final grandTotal = max(
                1,
                totals.fold<int>(0, (sum, t) => sum + t.totalSeconds),
              );
              return Column(
                children: totals.take(6).map((t) {
                  final pct = t.totalSeconds / grandTotal;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                t.subjectName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${_formatMinutes(t.totalMinutes)} (${(pct * 100).toStringAsFixed(0)}%)',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            minHeight: 6,
                            backgroundColor: Colors.white12,
                            color: AppTheme.focusPurple,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProductivityBreakdownCard(
    FocusAnalyticsSummary summary,
    AsyncValue<Map<String, dynamic>> weeklyAsync,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Productivity & Weekly Trends',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              Chip(
                backgroundColor: Colors.white10,
                label: Text(
                  'Habits Today: ${summary.habits.completionsToday}/${summary.habits.totalHabits}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              Chip(
                backgroundColor: Colors.white10,
                label: Text(
                  'Weekly Habit Completions: ${summary.habits.completionsThisWeek}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              Chip(
                backgroundColor: Colors.white10,
                label: Text(
                  'Pending Tasks: ${summary.tasks.pendingTasks}',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
          weeklyAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (weekly) {
              final rawWeeks = weekly['weeklyBreakdown'];
              if (rawWeeks is! List || rawWeeks.isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: rawWeeks.take(4).map((w) {
                    final map = w is Map ? w : const {};
                    final label =
                        (map['weekStart'] ?? map['label'] ?? 'Week').toString();
                    final mins =
                        (map['focusMinutes'] as num?)?.toInt() ?? 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Week of $label',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                          Text(
                            _formatMinutes(mins),
                            style: const TextStyle(
                              color: AppTheme.growthTeal,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _formatMinutes(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
}
