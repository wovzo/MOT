import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/features/camera/data/datasources/presence_event_local_store.dart';
import 'package:mind_on_track/features/camera/domain/entities/camera_state.dart';
import 'package:mind_on_track/features/camera/domain/entities/presence_session_summary.dart';
import 'package:mind_on_track/features/camera/domain/entities/presence_state.dart';
import 'package:mind_on_track/features/camera/domain/repositories/camera_repository.dart';
import 'package:mind_on_track/features/camera/domain/repositories/presence_detection_repository.dart';
import 'package:mind_on_track/features/camera/presentation/providers/camera_controller_provider.dart';
import 'package:mind_on_track/features/camera/presentation/providers/presence_detection_provider.dart';
import 'package:mind_on_track/features/camera/presentation/widgets/focus_summary_sheet.dart';
import 'package:mind_on_track/features/camera/presentation/widgets/presence_status_indicator.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';
import 'package:mind_on_track/features/timer/data/repositories/study_session_repository.dart';
import 'package:mind_on_track/features/timer/presentation/screens/timer_screen.dart';

class _FakeCameraController extends Fake implements CameraController {
  @override
  CameraValue get value => const CameraValue.uninitialized(
        CameraDescription(
          name: 'front',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 0,
        ),
      );

  @override
  Future<void> startImageStream(void Function(CameraImage) onLatestImageAvailable) async {}

  @override
  Future<void> stopImageStream() async {}

  @override
  Future<void> dispose() async {}
}

class _FakeCameraRepo implements CameraRepository {
  CameraPermissionStatus permission;
  bool settingsOpened = false;

  _FakeCameraRepo({
    this.permission = CameraPermissionStatus.granted,
  });

  @override
  Future<CameraPermissionStatus> checkAndRequestPermission() async =>
      permission;

  @override
  Future<bool> openSystemSettings() async {
    settingsOpened = true;
    return true;
  }

  @override
  Future<CameraInitResult> initializeCamera({
    required CameraLensOption preferredLens,
  }) async {
    return CameraInitResult(
      controller: _FakeCameraController(),
      activeLens: preferredLens,
      canSwitchCamera: false,
    );
  }

  @override
  Future<void> disposeController(CameraController? controller) async {}
}

class _FakePresenceRepo implements PresenceDetectionRepository {
  @override
  final bool isSupportedOnPlatform;
  final bool failInit;

  _FakePresenceRepo({
    this.isSupportedOnPlatform = true,
    this.failInit = false,
  });

  @override
  Future<void> initialize(PresenceConfig config) async {
    if (failInit) {
      throw Exception('Simulated detector failure');
    }
  }

  @override
  Future<PresenceDetectionResult> processCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) async {
    return PresenceDetectionResult(
      faceDetected: true,
      faceCount: 1,
      timestamp: DateTime.now(),
    );
  }

  @override
  Future<void> dispose() async {}
}

class _FakeStudySessionRepo extends StudySessionRepository {
  StudySession? active;
  final List<StudySession> history = [];
  int startCount = 0;
  int endCount = 0;
  int cancelCount = 0;

  _FakeStudySessionRepo({this.active}) : super(NetworkClient());

  @override
  Future<StudySession?> getActiveSession() async => active;

  @override
  Future<List<StudySession>> getStudySessions() async => List.of(history);

  @override
  Future<List<SubjectStudyTotal>> getSubjectTotals() async => [];

  @override
  Future<SyncFlushResult> flushPendingSync() async =>
      const SyncFlushResult(syncedCount: 0, remainingCount: 0);

  @override
  Future<int> getPendingSyncCount() async => 0;

  @override
  Future<StudySession> startSession(
    String title, {
    String? subjectId,
    String studyMode = 'Normal',
    int? targetDurationSeconds,
    int? breakDurationSeconds,
  }) async {
    startCount++;
    active = StudySession(
      id: 'session-$startCount',
      title: title,
      startTime: DateTime.now().subtract(const Duration(seconds: 5)),
      durationMinutes: 0,
      isCompleted: false,
      studyMode: studyMode,
    );
    return active!;
  }

  @override
  Future<StudySession> endSession(
    String sessionId, {
    int? accumulatedBreakSeconds,
    bool? wasCameraEnabled,
    int? cameraEnabledSeconds,
  }) async {
    endCount++;
    final ended = active!.copyWith(isCompleted: true, durationMinutes: 5);
    history.insert(0, ended);
    active = null;
    return ended;
  }

  @override
  Future<StudySession> cancelSession(String sessionId) async {
    cancelCount++;
    final cancelled = active!.copyWith(isCancelled: true);
    active = null;
    return cancelled;
  }
}

Widget _wrapTimer({
  required _FakeStudySessionRepo timerRepo,
  required _FakeCameraRepo cameraRepo,
  required _FakePresenceRepo presenceRepo,
  PresenceEventLocalStore? localStore,
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) {
  final store = localStore ?? PresenceEventLocalStore();
  return ProviderScope(
    overrides: [
      cameraRepositoryProvider.overrideWithValue(cameraRepo),
      presenceDetectionRepositoryProvider.overrideWithValue(presenceRepo),
      presenceEventLocalStoreProvider.overrideWithValue(store),
    ],
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: TimerScreen(repository: timerRepo),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 9D Verified Focus UI Tests', () {
    testWidgets('1-4. Privacy dialog first-time display, consent actions & persistence',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = PresenceEventLocalStore();
      final timerRepo = _FakeStudySessionRepo();
      final cameraRepo = _FakeCameraRepo();
      final presenceRepo = _FakePresenceRepo();

      await tester.pumpWidget(_wrapTimer(
        timerRepo: timerRepo,
        cameraRepo: cameraRepo,
        presenceRepo: presenceRepo,
        localStore: store,
      ));
      await tester.pumpAndSettle();

      // First-time enable shows privacy dialog
      final enableBtn = find.byKey(const Key('enableVerifiedFocusButton'));
      await tester.ensureVisible(enableBtn);
      await tester.tap(enableBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('privacyExplanationDialog')), findsOneWidget);
      expect(find.textContaining('Camera access is optional'), findsOneWidget);
      expect(find.textContaining('No facial recognition'), findsOneWidget);

      // 3. Continue without camera
      await tester.tap(find.byKey(const Key('privacyContinueWithoutCameraButton')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacyExplanationDialog')), findsNothing);
      expect(await store.getPrivacyConsent(), isFalse);

      // Tapping enable again when consent was false still asks before enabling camera
      await tester.ensureVisible(enableBtn);
      await tester.tap(enableBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('privacyExplanationDialog')), findsOneWidget);

      // 2 & 4. Continue and enable camera persists consent = true
      await tester.tap(find.byKey(const Key('privacyContinueWithCameraButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(await store.getPrivacyConsent(), isTrue);
      expect(find.byKey(const Key('disableVerifiedFocusButton')), findsOneWidget);
    });

    testWidgets('5. All 9 presence status labels render cleanly without enum names',
        (tester) async {
      const expected = <PresenceStatus, String>{
        PresenceStatus.initializing: 'Starting presence detection',
        PresenceStatus.present: 'Face detected',
        PresenceStatus.away: 'Face not detected',
        PresenceStatus.detectionPaused: 'Detection paused',
        PresenceStatus.detectionUnavailable: 'Presence detection unavailable',
        PresenceStatus.permissionDenied: 'Camera permission denied',
        PresenceStatus.cameraUnavailable: 'Camera unavailable',
        PresenceStatus.error: 'Detection error',
        PresenceStatus.stopped: 'Detection stopped',
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: expected.keys
                    .map((s) => PresenceStatusIndicator(status: s))
                    .toList(),
              ),
            ),
          ),
        ),
      );

      for (final entry in expected.entries) {
        expect(find.text(entry.value), findsOneWidget);
        expect(find.text(entry.key.name), findsNothing);
      }
    });

    testWidgets('6-8 & 14. Camera disabled, detection unavailable, permission denied & timer continues on failure',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = PresenceEventLocalStore();
      await store.savePrivacyConsent(true);

      // 6. Camera disabled state shows optional-feature message (not error)
      final timerRepo = _FakeStudySessionRepo();
      await tester.pumpWidget(_wrapTimer(
        timerRepo: timerRepo,
        cameraRepo: _FakeCameraRepo(),
        presenceRepo: _FakePresenceRepo(isSupportedOnPlatform: false),
        localStore: store,
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('Optional: Estimate how much'), findsOneWidget);

      // 7. Detection unavailable (e.g. Web) during active session
      await tester.tap(find.text('START FOCUS'));
      await tester.pumpAndSettle();

      final enableBtn = find.byKey(const Key('enableVerifiedFocusButton'));
      await tester.ensureVisible(enableBtn);
      await tester.tap(enableBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Presence detection unavailable'), findsOneWidget);
      expect(find.textContaining('study timer continues normally'), findsOneWidget);
      expect(find.text('FOCUSING'), findsOneWidget);
    });

    testWidgets('8 & 14. Permission denied & detection failure keep timer running',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = PresenceEventLocalStore();
      await store.savePrivacyConsent(true);

      await tester.pumpWidget(_wrapTimer(
        timerRepo: _FakeStudySessionRepo(),
        cameraRepo: _FakeCameraRepo(permission: CameraPermissionStatus.denied),
        presenceRepo: _FakePresenceRepo(failInit: true),
        localStore: store,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('START FOCUS'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('enableVerifiedFocusButton')));
      await tester.tap(find.byKey(const Key('enableVerifiedFocusButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.descendant(
          of: find.byKey(const Key('presenceStatusIndicator')),
          matching: find.text('Camera permission denied'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('verifiedFocusOpenSettingsButton')), findsOneWidget);
      expect(find.text('FOCUSING'), findsOneWidget);
    });

    testWidgets('9 & 18. Present/Away/Unverified counters & no stale Present status after detection stops',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = PresenceEventLocalStore();
      await store.savePrivacyConsent(true);

      final timerRepo = _FakeStudySessionRepo();
      final container = ProviderContainer(
        overrides: [
          cameraRepositoryProvider.overrideWithValue(_FakeCameraRepo()),
          presenceDetectionRepositoryProvider.overrideWithValue(_FakePresenceRepo()),
          presenceEventLocalStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: TimerScreen(repository: timerRepo),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('START FOCUS'));
      await tester.pumpAndSettle();

      final controller = container.read(presenceDetectionProvider.notifier);
      final t0 = DateTime(2026, 12, 3, 10, 0, 0);
      await controller.startDetection(sessionId: 'session-1', isOptedIn: true, now: t0);
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: true,
        faceCount: 1,
        timestamp: t0.add(const Duration(seconds: 10)),
      ));
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: t0.add(const Duration(seconds: 40)),
      ));
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: t0.add(const Duration(seconds: 55)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Face not detected'), findsOneWidget);
      expect(find.byKey(const Key('presentDurationCounter')), findsOneWidget);
      expect(find.byKey(const Key('awayDurationCounter')), findsOneWidget);
      expect(find.byKey(const Key('unverifiedDurationCounter')), findsOneWidget);

      // Disable detection -> stops immediately, no stale Present/Away status
      await tester.ensureVisible(find.byKey(const Key('disableVerifiedFocusButton')));
      await tester.tap(find.byKey(const Key('disableVerifiedFocusButton')));
      await tester.pumpAndSettle();

      expect(find.text('Detection stopped'), findsOneWidget);
      expect(find.text('Face detected'), findsNothing);
    });

    testWidgets('10-12. FocusSummarySheet renders valid, unavailable, and partially unverified summaries',
        (tester) async {
      // 10. Valid presence data
      final validSummary = PresenceSessionSummary(
        sessionId: 's1',
        totalSessionSeconds: 600,
        estimatedPresentSeconds: 450,
        estimatedAwaySeconds: 150,
        unverifiedSeconds: 0,
        detectionAvailableSeconds: 600,
        awayCount: 2,
        returnCount: 2,
        presencePercentage: 75.0,
        isFinalized: true,
        sessionStartedAt: DateTime(2026, 12, 3, 10),
        finalizedAt: DateTime(2026, 12, 3, 10, 10),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FocusSummarySheet(summary: validSummary, sessionTitle: 'Math'),
          ),
        ),
      );
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('7m 30s'), findsOneWidget);
      expect(find.text('2m 30s'), findsOneWidget);
      expect(find.textContaining('does not measure attention'), findsOneWidget);

      // 11. Zero detection availability -> never displays 0%
      final unavailableSummary = PresenceSessionSummary(
        sessionId: 's2',
        totalSessionSeconds: 300,
        estimatedPresentSeconds: 0,
        estimatedAwaySeconds: 0,
        unverifiedSeconds: 300,
        detectionAvailableSeconds: 0,
        awayCount: 0,
        returnCount: 0,
        presencePercentage: null,
        isFinalized: true,
        sessionStartedAt: DateTime(2026, 12, 3, 10),
        finalizedAt: DateTime(2026, 12, 3, 10, 5),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FocusSummarySheet(summary: unavailableSummary),
          ),
        ),
      );
      expect(find.text('Presence data unavailable'), findsOneWidget);
      expect(find.text('0%'), findsNothing);
      expect(find.textContaining('recorded normally'), findsOneWidget);

      // 12. Partially unverified time shown separately & basis explained
      final partialSummary = PresenceSessionSummary(
        sessionId: 's3',
        totalSessionSeconds: 500,
        estimatedPresentSeconds: 300,
        estimatedAwaySeconds: 100,
        unverifiedSeconds: 100,
        detectionAvailableSeconds: 400,
        awayCount: 1,
        returnCount: 1,
        presencePercentage: 75.0,
        isFinalized: true,
        sessionStartedAt: DateTime(2026, 12, 3, 10),
        finalizedAt: DateTime(2026, 12, 3, 10, 8),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FocusSummarySheet(summary: partialSummary),
          ),
        ),
      );
      expect(find.text('75%'), findsOneWidget);
      expect(find.textContaining('1m 40s unverified excluded'), findsOneWidget);
    });

    testWidgets('13. Cancelled session does not show FocusSummarySheet',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = PresenceEventLocalStore();
      await store.savePrivacyConsent(true);

      final timerRepo = _FakeStudySessionRepo();
      await tester.pumpWidget(_wrapTimer(
        timerRepo: timerRepo,
        cameraRepo: _FakeCameraRepo(),
        presenceRepo: _FakePresenceRepo(),
        localStore: store,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.text('START FOCUS'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('cancelSessionButton')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();

      expect(timerRepo.cancelCount, 1);
      expect(find.byKey(const Key('focusSummarySheet')), findsNothing);
    });

    testWidgets('15-16. Responsive layouts with zero overflow at 390x844, 800x700, 1280x800',
        (tester) async {
      final sizes = [
        const Size(390, 844),
        const Size(800, 700),
        const Size(1280, 800),
      ];

      for (final size in sizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(_wrapTimer(
          timerRepo: _FakeStudySessionRepo(),
          cameraRepo: _FakeCameraRepo(),
          presenceRepo: _FakePresenceRepo(),
          size: size,
          textScale: 1.25,
        ));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'Unexpected overflow/exception at $size');
        expect(find.byKey(const Key('verifiedFocusPanel')), findsOneWidget);
      }
      tester.view.resetPhysicalSize();
    });

    testWidgets('17. Recovered interrupted session UI shows Detection paused without auto-enabling camera',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = PresenceEventLocalStore();
      final t0 = DateTime.now().subtract(const Duration(minutes: 5));
      await store.saveRecoverableState(RecoverablePresenceState(
        sessionId: 'rec-1',
        sessionStartedAt: t0,
        lastHeartbeatAt: t0.add(const Duration(minutes: 2)),
        lastKnownStatus: 'present',
        isOptedIn: true,
      ));

      final timerRepo = _FakeStudySessionRepo(
        active: StudySession(
          id: 'rec-1',
          title: 'Recovered Session',
          startTime: t0,
          durationMinutes: 0,
          isCompleted: false,
          studyMode: 'Normal',
        ),
      );

      await tester.pumpWidget(_wrapTimer(
        timerRepo: timerRepo,
        cameraRepo: _FakeCameraRepo(),
        presenceRepo: _FakePresenceRepo(),
        localStore: store,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Detection paused'), findsOneWidget);
      expect(find.byKey(const Key('enableVerifiedFocusButton')), findsOneWidget);
    });
  });
}
