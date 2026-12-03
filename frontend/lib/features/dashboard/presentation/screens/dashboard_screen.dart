import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../analytics/presentation/screens/analytics_screen.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../classroom/presentation/screens/classroom_join_screen.dart';
import '../../../daily_goals/presentation/screens/daily_goals_screen.dart';
import '../../../focus_mode/presentation/screens/focus_mode_screen.dart';
import '../../../gamification/presentation/screens/achievements_screen.dart';
import '../../../habits/presentation/screens/habit_dashboard_screen.dart';
import '../../../notifications/presentation/providers/notifications_providers.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../planner/presentation/screens/exams_screen.dart';
import '../../../planner/presentation/screens/planner_screen.dart';
import '../../../planner/presentation/screens/revisions_screen.dart';
import '../../../planner/presentation/screens/syllabus_screen.dart';
import '../../../subjects/presentation/screens/subjects_screen.dart';
import '../../../tasks/presentation/screens/task_dashboard_screen.dart';
import '../../../timer/presentation/screens/timer_screen.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../data/models/dashboard_summary_model.dart';
import '../providers/dashboard_provider.dart';

class DashboardScreen extends ConsumerWidget {
  final VoidCallback? onNavigateToTasks;
  final VoidCallback? onNavigateToHabits;
  final VoidCallback? onNavigateToTimer;
  final VoidCallback? onNavigateToAnalytics;
  final VoidCallback? onNavigateToPlanner;

  const DashboardScreen({
    super.key,
    this.onNavigateToTasks,
    this.onNavigateToHabits,
    this.onNavigateToTimer,
    this.onNavigateToAnalytics,
    this.onNavigateToPlanner,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(dashboardSummaryProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text(
          'Mind On Track',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          Builder(
            builder: (context) {
              final unreadCount = summaryAsync.hasValue
                  ? (ref.watch(unreadNotificationCountProvider).valueOrNull ?? 0)
                  : 0;
              return IconButton(
                tooltip: 'Notifications',
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  label: Text('$unreadCount'),
                  child: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.white70,
                  ),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  );
                },
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.shield_outlined, color: AppTheme.focusPurple),
            tooltip: 'Focus Mode',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FocusModeScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.bar_chart_rounded, color: Colors.white70),
            tooltip: 'Study Analytics',
            onPressed: () {
              if (onNavigateToAnalytics != null) {
                onNavigateToAnalytics!();
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.video_camera_front_outlined, color: AppTheme.growthTeal),
            tooltip: 'Live Study Room',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ClassroomJoinScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            tooltip: 'Refresh',
            onPressed: () => ref.refresh(dashboardSummaryProvider.future),
          ),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppTheme.focusPurple),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                const SizedBox(height: 16),
                Text(
                  'Failed to load dashboard',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => ref.refresh(dashboardSummaryProvider.future),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                )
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
                onRefresh: () async => ref.refresh(dashboardSummaryProvider.future),
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Greeting & Gamification Bar
                            _buildHeader(context, ref, summary),
                            const SizedBox(height: 16),

                            // 2. Active Focus Session Banner (if running or paused)
                            if (summary.activeSession != null) ...[
                              _buildActiveSessionBanner(context, ref, summary.activeSession!),
                              const SizedBox(height: 16),
                            ],

                            if (isWide) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildDailyGoalCard(context, ref, summary.dailyGoal)),
                                  const SizedBox(width: 16),
                                  Expanded(child: _buildWeeklyActivityCard(context, summary.weeklyActivity)),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildTasksAndHabitsRow(context, summary)),
                                  const SizedBox(width: 16),
                                  Expanded(child: _buildSubjectsSection(context, ref, summary.subjects)),
                                ],
                              ),
                              const SizedBox(height: 16),
                            ] else ...[
                              // 3. Daily Study Goal Card
                              _buildDailyGoalCard(context, ref, summary.dailyGoal),
                              const SizedBox(height: 16),

                              // 4. Weekly Activity Summary (7 Days)
                              _buildWeeklyActivityCard(context, summary.weeklyActivity),
                              const SizedBox(height: 16),

                              // 5. Tasks and Habits Progress Grid
                              _buildTasksAndHabitsRow(context, summary),
                              const SizedBox(height: 16),

                              // 6. Subjects Overview
                              _buildSubjectsSection(context, ref, summary.subjects),
                              const SizedBox(height: 16),
                            ],

                            // 6b. Phase 5: Planner, Exam Countdown, Revisions & Syllabus
                            _buildPlannerAndExamSection(context, summary),
                            const SizedBox(height: 16),

                            // 7. Recent Study Sessions
                            _buildRecentSessionsSection(context, ref, summary.recentSessions),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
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

  Widget _buildPlannerAndExamSection(
    BuildContext context,
    DashboardSummary summary,
  ) {
    final nextExam = summary.nextExam;
    final revisions = summary.upcomingRevisions;
    final syllabusPct = summary.syllabusProgressPercentage;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.calendar_month_rounded,
                        color: AppTheme.focusPurple, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Planner & Exam Prep',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  if (onNavigateToPlanner != null) {
                    onNavigateToPlanner!();
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PlannerScreen()),
                    );
                  }
                },
                child: const Text('Open Planner'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ExamsScreen()),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.streakAmber.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Next Exam',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        nextExam != null ? nextExam.name : 'No upcoming exam',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        nextExam != null
                            ? (nextExam.isToday
                                ? 'TODAY'
                                : 'In ${nextExam.daysRemaining} days')
                            : 'Tap to schedule',
                        style: const TextStyle(
                          color: AppTheme.streakAmber,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RevisionsScreen()),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.focusPurple.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Upcoming Revisions',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        revisions.isNotEmpty
                            ? '${revisions.length} scheduled'
                            : 'No revisions due',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        revisions.isNotEmpty
                            ? revisions.first.title
                            : 'Tap to plan revision',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.focusPurple,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SyllabusScreen()),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.growthTeal.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Syllabus Progress',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${syllabusPct.toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: AppTheme.growthTeal,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: (syllabusPct / 100.0).clamp(0.0, 1.0),
                        backgroundColor: Colors.white12,
                        color: AppTheme.growthTeal,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tap to manage chapters',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, WidgetRef ref, DashboardSummary summary) {
    final streak = summary.streak;
    final game = summary.gamification;
    final profileAsync = ref.watch(userProfileProvider);
    final displayName = profileAsync.maybeWhen(
      data: (p) => p.displayName.trim().isNotEmpty ? p.displayName.trim() : 'Scholar',
      orElse: () => 'Scholar',
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Welcome back,',
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayName,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),

              // Streak Badge
              Tooltip(
                message: 'Habit Streak • Best: ${streak.longestStreak} days',
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: streak.isActiveToday
                        ? AppTheme.streakAmber.withOpacity(0.2)
                        : Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: streak.isActiveToday
                          ? AppTheme.streakAmber.withOpacity(0.6)
                          : Colors.white.withOpacity(0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department_rounded,
                        color: streak.isActiveToday ? AppTheme.streakAmber : Colors.white54,
                        size: 20,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${streak.currentStreak} ${streak.currentStreak == 1 ? "Day" : "Days"}',
                        style: TextStyle(
                          color: streak.isActiveToday ? AppTheme.streakAmber : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Gamification Level and XP progress
          InkWell(
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AchievementsScreen()),
              );
              ref.invalidate(dashboardSummaryProvider);
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.focusPurple.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.military_tech_rounded, color: AppTheme.focusPurple, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Level ${game.level}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              '${game.totalXp} XP',
                              style: const TextStyle(
                                color: AppTheme.growthTeal,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: game.progressFraction.clamp(0.0, 1.0),
                            backgroundColor: Colors.white.withOpacity(0.1),
                            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.focusPurple),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveSessionBanner(BuildContext context, WidgetRef ref, StudySession session) {
    final statusText = session.isPaused ? 'PAUSED' : 'IN PROGRESS';
    final statusColor = session.isPaused ? AppTheme.streakAmber : AppTheme.growthTeal;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.focusPurple.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.focusPurple.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ACTIVE STUDY SESSION • $statusText',
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      session.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Elapsed: ${session.durationMinutes} min (${session.elapsedSeconds}s)',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  if (onNavigateToTimer != null) {
                    onNavigateToTimer!();
                  } else {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TimerScreen()),
                    );
                    ref.invalidate(dashboardSummaryProvider);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.focusPurple,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.timer, size: 16),
                label: const Text('Open Timer', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyGoalCard(BuildContext context, WidgetRef ref, dynamic goal) {
    final actual = goal.actualMinutes as int;
    final target = goal.targetMinutes as int;
    final remaining = goal.remainingMinutes as int;
    final percentage = (goal.progressPercentage as double).clamp(0.0, 100.0);
    final isAchieved = goal.isAchieved as bool;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.growthTeal.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.track_changes_rounded, color: AppTheme.growthTeal, size: 20),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'Daily Study Goal',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DailyGoalsScreen()),
                  );
                  ref.invalidate(dashboardSummaryProvider);
                },
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Text('Configure', style: TextStyle(color: AppTheme.focusPurple, fontSize: 13)),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 16, color: AppTheme.focusPurple),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Circular progress indicator
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: percentage / 100.0,
                      backgroundColor: Colors.white.withOpacity(0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isAchieved ? AppTheme.growthTeal : AppTheme.focusPurple,
                      ),
                      strokeWidth: 8,
                    ),
                    Text(
                      '${percentage.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$actual / $target mins',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (isAchieved)
                      const Row(
                        children: [
                          Icon(Icons.check_circle_rounded, color: AppTheme.growthTeal, size: 16),
                          SizedBox(width: 4),
                          Text(
                            'Goal completed today! 🎉',
                            style: TextStyle(color: AppTheme.growthTeal, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ],
                      )
                    else
                      Text(
                        '$remaining mins remaining today',
                        style: const TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      '${goal.completedSessionsCount} sessions completed today',
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyActivityCard(BuildContext context, List<DashboardDayActivity> activity) {
    final maxMinutes = activity.map((a) => a.focusMinutes).fold<int>(60, (max, m) => m > max ? m : max);
    final totalWeekMinutes = activity.fold<int>(0, (sum, a) => sum + a.focusMinutes);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Weekly Focus Activity',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$totalWeekMinutes mins total',
                style: const TextStyle(color: AppTheme.growthTeal, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // 7-Day bar graph
          SizedBox(
            height: 110,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: activity.map((day) {
                final barHeight = maxMinutes > 0
                    ? ((day.focusMinutes / maxMinutes) * 60).clamp(4.0, 60.0)
                    : 4.0;
                final isToday = day == activity.last;

                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      day.focusMinutes > 0 ? '${day.focusMinutes}m' : '',
                      style: const TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 18,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: day.focusMinutes > 0
                            ? (isToday ? AppTheme.growthTeal : AppTheme.focusPurple)
                            : Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      day.dayLabel,
                      style: TextStyle(
                        color: isToday ? Colors.white : Colors.white60,
                        fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                        fontSize: 11,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTasksAndHabitsRow(BuildContext context, DashboardSummary summary) {
    return Row(
      children: [
        // Tasks Card
        Expanded(
          child: InkWell(
            onTap: () {
              if (onNavigateToTasks != null) {
                onNavigateToTasks!();
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TaskDashboardScreen()),
                );
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1B3A),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.growthTeal.withOpacity(0.15),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_circle_outline, color: AppTheme.growthTeal, size: 18),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Daily Tasks', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    '${summary.tasks.completedCount}/${summary.tasks.totalCount}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${summary.tasks.completionPercentage.toStringAsFixed(0)}% done',
                    style: const TextStyle(color: AppTheme.growthTeal, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Habits Card
        Expanded(
          child: InkWell(
            onTap: () {
              if (onNavigateToHabits != null) {
                onNavigateToHabits!();
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HabitDashboardScreen()),
                );
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1B3A),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppTheme.focusPurple.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.repeat_rounded, color: AppTheme.focusPurple, size: 18),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white38, size: 18),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Habits Today', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 4),
                  Text(
                    '${summary.habits.completedTodayCount}/${summary.habits.totalCount}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${summary.habits.completionPercentage.toStringAsFixed(0)}% completed',
                    style: const TextStyle(color: AppTheme.focusPurple, fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Habit Streak: ${summary.streak.currentStreak}d',
                    style: const TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubjectsSection(BuildContext context, WidgetRef ref, dynamic subjects) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Subjects',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              InkWell(
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SubjectsScreen()),
                  );
                  ref.invalidate(dashboardSummaryProvider);
                },
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Text('Manage', style: TextStyle(color: AppTheme.focusPurple, fontSize: 13)),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 16, color: AppTheme.focusPurple),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (subjects.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No subjects created yet. Add subjects to categorize your study time.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: subjects.map<Widget>((subject) {
                Color chipColor = AppTheme.focusPurple;
                if (subject.colorHex != null && subject.colorHex!.isNotEmpty) {
                  try {
                    chipColor = Color(int.parse(subject.colorHex!.replaceFirst('#', '0xFF')));
                  } catch (_) {}
                }

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: chipColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: chipColor.withOpacity(0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: chipColor),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        subject.name,
                        style: TextStyle(
                          color: chipColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildRecentSessionsSection(BuildContext context, WidgetRef ref, dynamic recentSessions) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Recent Study Sessions',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              InkWell(
                onTap: () async {
                  if (onNavigateToTimer != null) {
                    onNavigateToTimer!();
                  } else {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TimerScreen()),
                    );
                    ref.invalidate(dashboardSummaryProvider);
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Text('Timer', style: TextStyle(color: AppTheme.focusPurple, fontSize: 13)),
                      SizedBox(width: 2),
                      Icon(Icons.chevron_right, size: 16, color: AppTheme.focusPurple),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (recentSessions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No completed study sessions yet. Start your first session in the Timer tab!',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
            )
          else
            Column(
              children: [
                for (var index = 0; index < recentSessions.length; index++) ...[
                  if (index > 0)
                    Divider(color: Colors.white.withValues(alpha: 0.06), height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppTheme.focusPurple.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.timer_outlined, color: AppTheme.focusPurple, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              recentSessions[index].title,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${recentSessions[index].durationMinutes} minutes focused',
                              style: const TextStyle(color: Colors.white60, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.check_circle_outline, color: AppTheme.growthTeal, size: 18),
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
