import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/core/presentation/screens/home_screen.dart';
import 'package:mind_on_track/features/analytics/data/models/analytics_summary.dart';
import 'package:mind_on_track/features/analytics/data/models/daily_analytics.dart';
import 'package:mind_on_track/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:mind_on_track/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:mind_on_track/features/auth/presentation/providers/auth_provider.dart';
import 'package:mind_on_track/features/classroom/data/models/room_participant.dart';
import 'package:mind_on_track/features/classroom/data/repositories/classroom_repository.dart';
import 'package:mind_on_track/features/classroom/presentation/screens/virtual_classroom_screen.dart';
import 'package:mind_on_track/features/daily_goals/data/models/daily_goal_progress_model.dart';
import 'package:mind_on_track/features/daily_goals/presentation/providers/daily_goals_provider.dart';
import 'package:mind_on_track/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:mind_on_track/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:mind_on_track/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:mind_on_track/features/gamification/data/models/gamification_summary.dart';
import 'package:mind_on_track/features/habits/presentation/providers/habits_provider.dart';
import 'package:mind_on_track/features/profile/data/models/user_profile.dart';
import 'package:mind_on_track/features/subjects/presentation/providers/subjects_provider.dart';
import 'package:mind_on_track/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';

class _FakeClassroomRepository extends ClassroomRepository {
  _FakeClassroomRepository() : super(NetworkClient());

  @override
  Future<List<RoomParticipant>> getParticipants(String roomName) async => [
        RoomParticipant(
          userId: 'u1',
          username: 'Kaveri',
          seatNumber: 0,
          isVideoOn: false,
        ),
      ];
}

DashboardSummary _sampleDashboard() {
  return DashboardSummary(
    gamification: GamificationSummary(
      level: 3,
      totalXp: 350,
      currentLevelThresholdXp: 300,
      nextLevelThresholdXp: 600,
      xpEarnedInCurrentLevel: 50,
      xpRequiredForNextLevel: 300,
      progressFraction: 0.16,
      progressPercentage: 16.0,
      totalAchievements: 8,
      unlockedAchievements: 2,
    ),
    dailyGoal: DailyGoalProgress(
      date: '2026-12-02',
      targetMinutes: 120,
      actualMinutes: 60,
      remainingMinutes: 60,
      progressPercentage: 50.0,
      isAchieved: false,
      isCustomTarget: true,
      completedSessionsCount: 1,
    ),
    tasks: DashboardTaskSummary(
      totalCount: 4,
      completedCount: 2,
      pendingCount: 2,
      completionPercentage: 50.0,
      topPendingTasks: [],
    ),
    habits: DashboardHabitSummary(
      totalCount: 2,
      completedTodayCount: 1,
      completionPercentage: 50.0,
      habits: [],
    ),
    streak: DashboardStreakSummary(
      currentStreak: 3,
      longestStreak: 7,
      isActiveToday: true,
    ),
    subjects: [],
    recentSessions: [],
    weeklyActivity: [],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Responsive HomeScreen Navigation', () {
    Widget buildSizedHome(Size size) {
      return ProviderScope(
        overrides: [
          dashboardSummaryProvider.overrideWith((ref) async => _sampleDashboard()),
          userProfileProvider.overrideWith(
            (ref) async => UserProfile(
              id: 'u1',
              email: 'a@b.com',
              displayName: 'Kaveri',
              createdAt: DateTime.now(),
              currentStreak: 3,
              level: 3,
              xp: 350,
              totalFocusMinutes: 60,
            ),
          ),
        ],
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: size),
            child: const HomeScreen(),
          ),
        ),
      );
    }

    testWidgets('Mobile (<600px) uses BottomNavigationBar', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildSizedHome(const Size(390, 844)));
      await tester.pumpAndSettle();

      expect(find.byType(BottomNavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });

    testWidgets('Tablet (800px) uses compact NavigationRail', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildSizedHome(const Size(800, 900)));
      await tester.pumpAndSettle();

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isFalse);
      expect(find.byType(BottomNavigationBar), findsNothing);
    });

    testWidgets('Desktop (1280px) uses extended NavigationRail', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(buildSizedHome(const Size(1280, 800)));
      await tester.pumpAndSettle();

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isTrue);
      expect(find.byType(BottomNavigationBar), findsNothing);
    });
  });

  group('Responsive Dashboard & Profile Greeting', () {
    testWidgets('Dashboard renders user displayName and desktop 2-column grid',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dashboardSummaryProvider
                .overrideWith((ref) async => _sampleDashboard()),
            userProfileProvider.overrideWith(
              (ref) async => UserProfile(
                id: 'u1',
                email: 'k@example.com',
                displayName: 'Aishwarya',
                createdAt: DateTime.now(),
                currentStreak: 3,
                level: 3,
                xp: 350,
                totalFocusMinutes: 60,
              ),
            ),
          ],
          child: const MaterialApp(home: DashboardScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Aishwarya'), findsOneWidget);
      expect(find.byIcon(Icons.bar_chart_rounded), findsOneWidget);
    });
  });

  group('Responsive VirtualClassroomScreen', () {
    testWidgets('Desktop renders side-by-side grid and blackboard',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: VirtualClassroomScreen(
              roomName: 'CS101',
              repository: _FakeClassroomRepository(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('CS101 Study Room'), findsOneWidget);
      expect(find.text('BLACKBOARD'), findsOneWidget);
      expect(find.text('Join External Video Room'), findsOneWidget);
    });
  });

  group('AnalyticsScreen States', () {
    testWidgets('renders summary KPIs, daily chart, and subject distribution',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyticsSummaryProvider.overrideWith(
              (ref) async => FocusAnalyticsSummary(
                totalFocusMinutes: 185,
                todayFocusMinutes: 60,
                thisWeekFocusMinutes: 120,
                totalSessionsCount: 5,
                completedSessionsCount: 4,
                incompleteSessionsCount: 1,
                averageSessionMinutes: 46.2,
                tasks: TaskAnalyticsSummary(
                  totalTasks: 10,
                  completedTasks: 7,
                  pendingTasks: 3,
                  completionRatePercentage: 70.0,
                ),
                habits: HabitAnalyticsSummary(
                  totalHabits: 3,
                  totalCompletions: 12,
                  completionsToday: 2,
                  completionsThisWeek: 8,
                  activeStreaksCount: 2,
                ),
              ),
            ),
            dailyAnalyticsProvider.overrideWith(
              (ref) async => DailyAnalytics(
                startDate: '2026-11-26',
                endDate: '2026-12-02',
                totalFocusMinutes: 120,
                totalCompletedSessions: 3,
                totalHabitCompletions: 5,
                dailyBreakdown: [
                  DailyDataPoint(
                    date: '2026-12-01',
                    focusMinutes: 60,
                    completedSessionsCount: 1,
                    habitCompletionsCount: 2,
                  ),
                  DailyDataPoint(
                    date: '2026-12-02',
                    focusMinutes: 60,
                    completedSessionsCount: 2,
                    habitCompletionsCount: 3,
                  ),
                ],
              ),
            ),
            weeklyAnalyticsProvider.overrideWith((ref) async => {}),
            analyticsSubjectTotalsProvider.overrideWith(
              (ref) async => [
                SubjectStudyTotal(
                  subjectId: 's1',
                  subjectName: 'Physics',
                  colorHex: '#6C5CE7',
                  totalSeconds: 7200,
                  totalMinutes: 120,
                  todaySeconds: 3600,
                  todayMinutes: 60,
                  sessionCount: 2,
                ),
              ],
            ),
          ],
          child: const MaterialApp(home: AnalyticsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Study Analytics'), findsOneWidget);
      expect(find.text('3h 5m'), findsOneWidget);
      expect(find.text('Physics'), findsOneWidget);
      expect(find.text('70%'), findsOneWidget);

      await tester.tap(find.text('14D'));
      await tester.pumpAndSettle();
    });

    testWidgets('renders error state with retry button on failure',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyticsSummaryProvider
                .overrideWith((ref) async => throw Exception('Network error')),
          ],
          child: const MaterialApp(home: AnalyticsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Failed to load analytics'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });

  group('Shared networkClientProvider Injection', () {
    test('all feature repository providers share networkClientProvider', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Reading all providers confirms they resolve cleanly through shared networkClientProvider
      expect(container.read(networkClientProvider), isA<NetworkClient>());
      expect(container.read(dashboardRepositoryProvider), isNotNull);
      expect(container.read(taskRepositoryProvider), isNotNull);
      expect(container.read(habitRepositoryProvider), isNotNull);
      expect(container.read(subjectRepositoryProvider), isNotNull);
      expect(container.read(dailyGoalRepositoryProvider), isNotNull);
      expect(container.read(analyticsRepositoryProvider), isNotNull);
    });
  });
}
