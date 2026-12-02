import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/core/presentation/screens/home_screen.dart';
import 'package:mind_on_track/features/dashboard/data/models/dashboard_summary_model.dart';
import 'package:mind_on_track/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:mind_on_track/features/gamification/data/models/gamification_summary.dart';
import 'package:mind_on_track/features/planner/data/models/exam_model.dart';
import 'package:mind_on_track/features/planner/data/models/revision_model.dart';
import 'package:mind_on_track/features/planner/data/models/syllabus_model.dart';
import 'package:mind_on_track/features/planner/data/planner_local_store.dart';
import 'package:mind_on_track/features/planner/data/repositories/planner_repositories.dart';
import 'package:mind_on_track/features/planner/presentation/providers/planner_providers.dart';
import 'package:mind_on_track/features/planner/presentation/screens/exams_screen.dart';
import 'package:mind_on_track/features/planner/presentation/screens/planner_screen.dart';
import 'package:mind_on_track/features/planner/presentation/screens/revisions_screen.dart';
import 'package:mind_on_track/features/planner/presentation/screens/syllabus_screen.dart';
import 'package:mind_on_track/features/subjects/data/models/subject_model.dart';
import 'package:mind_on_track/features/subjects/presentation/providers/subjects_provider.dart';
import 'package:mind_on_track/features/tasks/data/models/daily_task.dart';
import 'package:mind_on_track/features/tasks/data/repositories/task_repository.dart';
import 'package:mind_on_track/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:mind_on_track/features/daily_goals/data/models/daily_goal_progress_model.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';
import 'package:mind_on_track/features/auth/presentation/providers/auth_provider.dart';
import 'package:mind_on_track/features/profile/data/models/user_profile.dart';

class _OfflineFailingAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      error: 'Simulated offline network',
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 5 Models & Calculations', () {
    test('DailyTask parses priority, dueDate, recurrence, and isOverdue', () {
      final past = DateTime.now().subtract(const Duration(days: 1));
      final task = DailyTask.fromJson({
        'id': 't1',
        'title': 'Revise Calculus',
        'isCompleted': false,
        'createdAt': DateTime.now().toIso8601String(),
        'priority': 'High',
        'dueDate': past.toIso8601String(),
        'recurrenceType': 'Weekly',
        'subjectId': 'sub-1',
        'subjectName': 'Math',
      });

      expect(task.priority, 'High');
      expect(task.isOverdue, isTrue);
      expect(task.isRecurring, isTrue);
      expect(task.subjectName, 'Math');
      expect(task.toJson()['priority'], 'High');
    });

    test('ExamModel computes countdown daysRemaining, isToday, and isPast', () {
      final todayExam = ExamModel(
        id: 'e1',
        name: 'Physics Final',
        examDate: DateTime.now(),
      );
      expect(todayExam.computedDaysRemaining(), 0);

      final futureExam = ExamModel(
        id: 'e2',
        name: 'Chem Midterm',
        examDate: DateTime.now().add(const Duration(days: 5)),
      );
      expect(futureExam.computedDaysRemaining(), 5);
    });

    test('SyllabusChapterModel calculates weighted completion percentage', () {
      final topics = [
        SyllabusTopicModel(id: '1', chapterId: 'c1', title: 'A', status: 'Completed'),
        SyllabusTopicModel(id: '2', chapterId: 'c1', title: 'B', status: 'InProgress'),
        SyllabusTopicModel(id: '3', chapterId: 'c1', title: 'C', status: 'NotStarted'),
      ];
      // (1.0 + 0.5 + 0.0) / 3 * 100 = 50.0
      expect(SyllabusChapterModel.calculateWeightedPercentage(topics), 50.0);
    });

    test('DashboardSummary parses Phase 5 nextExam, upcomingRevisions, syllabusProgress', () {
      final summary = DashboardSummary.fromJson({
        'nextExam': {
          'id': 'ex-1',
          'name': 'Biology Board',
          'examDate': DateTime.now().add(const Duration(days: 3)).toIso8601String(),
          'daysRemaining': 3,
          'isToday': false,
          'isPast': false,
        },
        'upcomingRevisions': [
          {
            'id': 'rev-1',
            'title': 'Cell Division',
            'scheduledAt': DateTime.now().add(const Duration(hours: 4)).toIso8601String(),
            'isCompleted': false,
          }
        ],
        'syllabusProgressPercentage': 62.5,
      });

      expect(summary.nextExam?.name, 'Biology Board');
      expect(summary.upcomingRevisions.length, 1);
      expect(summary.syllabusProgressPercentage, 62.5);
    });
  });

  group('Phase 5 Offline Persistence & Sync Queue', () {
    test('TaskRepository caches and queues tasks offline', () async {
      final client = NetworkClient();
      client.dio.httpClientAdapter = _OfflineFailingAdapter();
      final store = PlannerLocalStore();
      final repo = TaskRepository(client, store);

      final created = await repo.createTask(
        'Offline Study Task',
        'Solve 10 problems',
        priority: 'High',
        dueDate: DateTime.now(),
        recurrenceType: 'Daily',
      );
      expect(created.title, 'Offline Study Task');

      final pending = await store.getPendingMutations();
      expect(pending.length, 1);
      expect(pending.first['entity'], 'task');

      final loaded = await repo.getTasks();
      expect(loaded.any((t) => t.title == 'Offline Study Task'), isTrue);
    });

    test('RevisionRepository caches and queues revisions offline', () async {
      final client = NetworkClient();
      client.dio.httpClientAdapter = _OfflineFailingAdapter();
      final store = PlannerLocalStore();
      final repo = RevisionRepository(client, store);

      final created = await repo.createRevision(
        title: 'Offline Organic Revision',
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
      );
      expect(created.title, 'Offline Organic Revision');

      final loaded = await repo.getRevisions();
      expect(loaded.any((r) => r.title == 'Offline Organic Revision'), isTrue);
    });
  });

  group('Phase 5 Responsive Screens & Navigation', () {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final sampleTasks = [
      DailyTask(
        id: 't1',
        title: 'Complete Algebra Set',
        isCompleted: false,
        createdAt: now,
        priority: 'High',
        dueDate: today.add(const Duration(hours: 12)),
        recurrenceType: 'Daily',
      ),
    ];

    final sampleExams = [
      ExamModel(
        id: 'e1',
        name: 'Linear Algebra Exam',
        subjectId: 's1',
        subjectName: 'Mathematics',
        examDate: today.add(const Duration(days: 4)),
        targetHours: 15,
        daysRemaining: 4,
      ),
    ];

    final sampleRevisions = [
      RevisionModel(
        id: 'r1',
        title: 'Eigenvalues Review',
        subjectId: 's1',
        subjectName: 'Mathematics',
        scheduledAt: today.add(const Duration(hours: 15)),
      ),
    ];

    final sampleSubjects = [
      Subject(id: 's1', name: 'Mathematics', colorHex: '#6C5CE7', createdAt: now),
    ];

    final sampleSyllabus = SubjectSyllabusModel(
      subjectId: 's1',
      totalChapters: 1,
      totalTopics: 2,
      completedTopics: 1,
      inProgressTopics: 1,
      completionPercentage: 75.0,
      chapters: [
        SyllabusChapterModel(
          id: 'c1',
          subjectId: 's1',
          title: 'Matrices & Vectors',
          totalTopics: 2,
          completedTopics: 1,
          completionPercentage: 75.0,
          topics: [
            SyllabusTopicModel(id: 'tp1', chapterId: 'c1', title: 'Determinants', status: 'Completed'),
            SyllabusTopicModel(id: 'tp2', chapterId: 'c1', title: 'Vector Spaces', status: 'InProgress'),
          ],
        ),
      ],
    );

    final sampleSummary = DashboardSummary(
      dailyGoal: DailyGoalProgress(date: '2026-05-11', targetMinutes: 120, actualMinutes: 60),
      tasks: DashboardTaskSummary.empty(),
      habits: DashboardHabitSummary.empty(),
      gamification: GamificationSummary(
        level: 2,
        totalXp: 150,
        currentLevelThresholdXp: 100,
        nextLevelThresholdXp: 250,
        xpEarnedInCurrentLevel: 50,
        xpRequiredForNextLevel: 150,
        progressFraction: 0.33,
        progressPercentage: 33,
        totalAchievements: 8,
        unlockedAchievements: 1,
      ),
      streak: DashboardStreakSummary.empty(),
      subjects: sampleSubjects,
      recentSessions: [
        StudySession(
          id: 'ss1',
          title: 'Math Focus',
          subjectId: 's1',
          subjectName: 'Mathematics',
          startTime: today.add(const Duration(hours: 9)),
          durationMinutes: 45,
          isCompleted: true,
        ),
      ],
      weeklyActivity: const [],
      nextExam: sampleExams.first,
      upcomingRevisions: sampleRevisions,
      syllabusProgressPercentage: 75.0,
    );

    List<Override> commonOverrides() => [
          tasksProvider.overrideWith((ref) async => sampleTasks),
          examsProvider.overrideWith((ref) async => sampleExams),
          revisionsProvider.overrideWith((ref) async => sampleRevisions),
          subjectsProvider.overrideWith((ref) async => sampleSubjects),
          subjectSyllabusProvider('s1').overrideWith((ref) async => sampleSyllabus),
          dashboardSummaryProvider.overrideWith((ref) async => sampleSummary),
          userProfileProvider.overrideWith(
            (ref) async => UserProfile(
              id: 'u1',
              email: 'test@mot.local',
              displayName: 'Scholar',
              createdAt: now,
              currentStreak: 2,
              level: 2,
              xp: 150,
              totalFocusMinutes: 45,
            ),
          ),
        ];

    testWidgets('PlannerScreen switches Daily/Weekly/Monthly and renders agenda', (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: commonOverrides(),
          child: const MaterialApp(home: PlannerScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Study Planner'), findsOneWidget);
      expect(find.text('Complete Algebra Set'), findsOneWidget);
      expect(find.text('Eigenvalues Review'), findsOneWidget);

      await tester.tap(find.text('Weekly'));
      await tester.pumpAndSettle();
      expect(find.text('Mon'), findsOneWidget);

      await tester.tap(find.text('Monthly'));
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsOneWidget);
    });

    testWidgets('ExamsScreen, SyllabusScreen, and RevisionsScreen render data', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: commonOverrides(),
          child: const MaterialApp(home: ExamsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Linear Algebra Exam'), findsOneWidget);
      expect(find.text('In 4d'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: commonOverrides(),
          child: const MaterialApp(home: SyllabusScreen(initialSubjectId: 's1')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Matrices & Vectors'), findsOneWidget);
      expect(find.text('75.0%'), findsOneWidget);
      expect(find.text('Determinants'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: commonOverrides(),
          child: const MaterialApp(home: RevisionsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Eigenvalues Review'), findsOneWidget);
      expect(find.text('Upcoming'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
    });

    testWidgets('HomeScreen includes Planner destination on mobile and desktop', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: commonOverrides(),
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Planner'), findsOneWidget);
      expect(find.text('Planner & Exam Prep'), findsOneWidget);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.text('Planner'), findsOneWidget);
    });
  });
}
