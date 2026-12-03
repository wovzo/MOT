import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/features/focus_mode/data/datasources/focus_profile_local_datasource.dart';
import 'package:mind_on_track/features/focus_mode/data/repositories/focus_profile_repository_impl.dart';
import 'package:mind_on_track/features/focus_mode/data/services/method_channel_app_restriction_service.dart';
import 'package:mind_on_track/features/focus_mode/data/services/web_app_restriction_service.dart';
import 'package:mind_on_track/features/focus_mode/domain/entities/focus_profile.dart';
import 'package:mind_on_track/features/focus_mode/domain/entities/focus_restriction_state.dart';
import 'package:mind_on_track/features/focus_mode/domain/entities/installed_app_info.dart';
import 'package:mind_on_track/features/focus_mode/domain/repositories/app_restriction_service.dart';
import 'package:mind_on_track/features/focus_mode/presentation/providers/focus_mode_providers.dart';
import 'package:mind_on_track/features/focus_mode/presentation/screens/active_focus_session_screen.dart';
import 'package:mind_on_track/features/focus_mode/presentation/screens/app_selection_screen.dart';
import 'package:mind_on_track/features/focus_mode/presentation/screens/focus_mode_screen.dart';
import 'package:mind_on_track/features/timer/data/local/timer_local_store.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';
import 'package:mind_on_track/features/timer/data/repositories/study_session_repository.dart';

class FakeAppRestrictionService implements AppRestrictionService {
  FocusPlatformCapabilities capabilities;
  List<InstalledAppInfo> apps;
  int startCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  int recoverCalls = 0;
  bool shouldEnforce;
  bool throwOnPause;
  bool throwOnResume;
  RestrictionActivationResult? nativeStatusOverride;
  bool _currentlyEnforced = false;

  FakeAppRestrictionService({
    required this.capabilities,
    this.apps = const [],
    this.shouldEnforce = true,
    this.throwOnPause = false,
    this.throwOnResume = false,
    this.nativeStatusOverride,
  });

  @override
  Future<FocusPlatformCapabilities> getPlatformCapabilities() async =>
      capabilities;

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() async => apps;

  @override
  Future<bool> requestRequiredPermissions() async =>
      capabilities.isReadyToEnforce;

  @override
  Future<void> openPlatformPermissionSettings() async {}

  @override
  Future<RestrictionActivationResult> startRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  }) async {
    startCalls++;
    if (!capabilities.isReadyToEnforce || !shouldEnforce) {
      return RestrictionActivationResult(
        status: capabilities.status ==
                PlatformCapabilityStatus.requiresEntitlement
            ? RestrictionEnforcementStatus.requiresEntitlement
            : RestrictionEnforcementStatus.permissionDenied,
        isEnforced: false,
        message: capabilities.explanation,
      );
    }
    _currentlyEnforced = true;
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.active,
      isEnforced: true,
      message: 'Fake test restrictions active.',
    );
  }

  @override
  Future<RestrictionActivationResult> pauseRestrictions({
    required String sessionId,
  }) async {
    pauseCalls++;
    if (throwOnPause) {
      throw Exception('Simulated pause failure');
    }
    _currentlyEnforced = false;
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.paused,
      isEnforced: false,
      message: 'Paused; restrictions released.',
    );
  }

  @override
  Future<RestrictionActivationResult> resumeRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  }) async {
    resumeCalls++;
    if (throwOnResume) {
      throw Exception('Simulated resume failure');
    }
    if (!capabilities.isReadyToEnforce || !shouldEnforce) {
      _currentlyEnforced = false;
      return const RestrictionActivationResult(
        status: RestrictionEnforcementStatus.permissionDenied,
        isEnforced: false,
        message: 'Cannot reactivate without permission.',
      );
    }
    _currentlyEnforced = true;
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.active,
      isEnforced: true,
      message: 'Restrictions reactivated.',
    );
  }

  @override
  Future<void> stopRestrictions({String? sessionId}) async {
    stopCalls++;
    _currentlyEnforced = false;
  }

  @override
  Future<RestrictionActivationResult> getRestrictionStatus() async {
    if (nativeStatusOverride != null) return nativeStatusOverride!;
    return RestrictionActivationResult(
      status: _currentlyEnforced
          ? RestrictionEnforcementStatus.active
          : RestrictionEnforcementStatus.inactive,
      isEnforced: _currentlyEnforced,
      message: _currentlyEnforced ? 'Active' : 'Inactive',
    );
  }

  @override
  Future<bool> recoverStaleState() async {
    recoverCalls++;
    _currentlyEnforced = false;
    return true;
  }
}

class FakeStudySessionRepository extends StudySessionRepository {
  StudySession? _active;
  bool cancelled = false;
  bool ended = false;

  FakeStudySessionRepository() : super(NetworkClient(), TimerLocalStore());

  @override
  Future<StudySession?> getActiveSession() async => _active;

  @override
  Future<StudySession> startSession(
    String title, {
    String? subjectId,
    String studyMode = 'Normal',
    int? targetDurationSeconds,
    int? breakDurationSeconds,
  }) async {
    final now = DateTime.now();
    _active = StudySession(
      id: 'session-1',
      title: title,
      subjectId: subjectId,
      startTime: now,
      lastResumedAt: now,
      durationMinutes: 0,
      isCompleted: false,
      isPaused: false,
      studyMode: studyMode,
      targetDurationSeconds: targetDurationSeconds,
      breakDurationSeconds: breakDurationSeconds,
    );
    return _active!;
  }

  @override
  Future<StudySession> pauseSession(String sessionId) async {
    _active = _active!.copyWith(
      isPaused: true,
      lastPausedAt: DateTime.now(),
      accumulatedSeconds: _active!.computeElapsedSeconds(),
      clearLastResumedAt: true,
    );
    return _active!;
  }

  @override
  Future<StudySession> resumeSession(String sessionId) async {
    _active = _active!.copyWith(
      isPaused: false,
      lastResumedAt: DateTime.now(),
      clearLastPausedAt: true,
    );
    return _active!;
  }

  @override
  Future<StudySession> endSession(
    String sessionId, {
    int? accumulatedBreakSeconds,
    bool? wasCameraEnabled = false,
    int? cameraEnabledSeconds = 0,
  }) async {
    ended = true;
    final done = _active!.copyWith(isCompleted: true, endTime: DateTime.now());
    _active = null;
    return done;
  }

  @override
  Future<StudySession> cancelSession(String sessionId) async {
    cancelled = true;
    final done = _active!.copyWith(isCancelled: true, endTime: DateTime.now());
    _active = null;
    return done;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FocusProfile Validation & Persistence', () {
    test('Default presets are valid and contain Study, Deep Work, Exam Prep',
        () {
      final presets = DefaultFocusProfiles.presets();
      expect(presets.length, 3);
      expect(presets.map((e) => e.name),
          containsAll(['Study', 'Deep Work', 'Exam Preparation']));
      for (final p in presets) {
        expect(p.validate(), isNull);
      }
    });

    test('Validation rejects empty name, out-of-range duration, and overlap',
        () {
      final now = DateTime.now();
      expect(
        FocusProfile(
          id: '1',
          name: '   ',
          studyMode: 'DeepFocus',
          defaultDurationMinutes: 45,
          updatedAt: now,
        ).validate(),
        isNotNull,
      );
      expect(
        FocusProfile(
          id: '2',
          name: 'Too Short',
          studyMode: 'DeepFocus',
          defaultDurationMinutes: 2,
          updatedAt: now,
        ).validate(),
        isNotNull,
      );
      expect(
        FocusProfile(
          id: '3',
          name: 'Overlap',
          studyMode: 'Exam',
          defaultDurationMinutes: 60,
          blockedAppIds: const ['com.instagram.android'],
          allowedAppIds: const ['com.instagram.android'],
          updatedAt: now,
        ).validate(),
        isNotNull,
      );
    });

    test('Repository persists create, toggle, and delete locally', () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final initial = await repo.getProfiles();
      expect(initial.length, 3);

      final custom = FocusProfile(
        id: 'custom-1',
        name: 'Math Sprint',
        studyMode: 'DeepFocus',
        defaultDurationMinutes: 50,
        blockedAppIds: const ['com.youtube'],
        allowedAppIds: const ['com.android.calculator2'],
        strictMode: true,
        updatedAt: DateTime.now(),
      );
      await repo.saveProfile(custom);

      var all = await repo.getProfiles();
      expect(all.any((p) => p.id == 'custom-1' && p.strictMode), isTrue);

      await repo.toggleProfileEnabled('custom-1', false);
      all = await repo.getProfiles();
      expect(all.firstWhere((p) => p.id == 'custom-1').isEnabled, isFalse);

      await repo.deleteProfile('custom-1');
      all = await repo.getProfiles();
      expect(all.any((p) => p.id == 'custom-1'), isFalse);
    });

    test('EssentialAppGuard protects MOT, dialer, and emergency apps', () {
      expect(EssentialAppGuard.isEssentialPackage('com.wovzo.mind_on_track'),
          isTrue);
      expect(
          EssentialAppGuard.isEssentialPackage('com.google.android.dialer'),
          isTrue);
      expect(EssentialAppGuard.isEssentialPackage('com.android.emergency'),
          isTrue);
      expect(EssentialAppGuard.isEssentialPackage('com.instagram.android'),
          isFalse);
    });
  });

  group('FocusSessionController Lifecycle & Recovery', () {
    test('Start, pause, resume, and end coordinate restrictions properly',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final fakeRestriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          hasUsageAccessPermission: true,
          hasOverlayPermission: true,
          explanation: 'Supported in test',
        ),
      );
      final fakeTimerRepo = FakeStudySessionRepository();

      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: fakeRestriction,
        studySessionRepository: fakeTimerRepo,
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      final profile = FocusProfile(
        id: 'exam-p',
        name: 'Exam Block',
        studyMode: 'Exam',
        defaultDurationMinutes: 90,
        blockedAppIds: const ['com.instagram.android'],
        allowedAppIds: const ['com.android.calculator2'],
        strictMode: true,
        updatedAt: DateTime.now(),
      );

      final started = await controller.startFocusSession(profile: profile);
      expect(started, isTrue);
      expect(fakeRestriction.startCalls, 1);
      expect(controller.state.activeSession?.studyMode, 'Exam');
      expect(controller.state.activeRestriction?.enforcementStatus,
          RestrictionEnforcementStatus.active);

      await controller.pauseFocusSession();
      expect(fakeRestriction.pauseCalls, 1);
      expect(controller.state.activeSession?.isPaused, isTrue);
      expect(controller.state.activeRestriction?.enforcementStatus,
          RestrictionEnforcementStatus.paused);

      await controller.resumeFocusSession();
      expect(fakeRestriction.resumeCalls, 1);
      expect(controller.state.activeSession?.isPaused, isFalse);
      expect(controller.state.activeRestriction?.enforcementStatus,
          RestrictionEnforcementStatus.active);

      final ended = await controller.endFocusSession();
      expect(ended, isTrue);
      expect(fakeTimerRepo.ended, isTrue);
      expect(fakeRestriction.stopCalls, 1);
      expect(await repo.getActiveRestrictionState(), isNull);
      controller.dispose();
    });

    test('Web / unsupported service runs timer without claiming blocking',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final webService = WebAppRestrictionService();
      final fakeTimerRepo = FakeStudySessionRepository();

      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: webService,
        studySessionRepository: fakeTimerRepo,
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      final profile = FocusProfile(
        id: 'web-p',
        name: 'Web Focus',
        studyMode: 'DeepFocus',
        defaultDurationMinutes: 45,
        blockedAppIds: const ['com.youtube'],
        updatedAt: DateTime.now(),
      );

      final started = await controller.startFocusSession(profile: profile);
      expect(started, isTrue);
      expect(controller.state.activeRestriction?.enforcementStatus,
          RestrictionEnforcementStatus.unsupported);
      expect(controller.state.activeRestriction?.statusMessage,
          contains('not supported in web browsers'));
      await controller.cancelFocusSession();
      expect(fakeTimerRepo.cancelled, isTrue);
      controller.dispose();
    });

    test('Restart recovery clears stale restrictions when no active session',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      await repo.saveActiveRestrictionState(
        ActiveRestrictionState(
          sessionId: 'stale-session',
          profileId: 'p1',
          profileName: 'Stale',
          studyMode: 'Exam',
          strictMode: true,
          blockedAppIds: const ['com.youtube'],
          allowedAppIds: const [],
          enforcementStatus: RestrictionEnforcementStatus.active,
          startedAt: DateTime.now().subtract(const Duration(hours: 2)),
          targetDurationMinutes: 60,
          statusMessage: 'Active',
        ),
      );

      final fakeRestriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Supported',
        ),
      );
      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: fakeRestriction,
        studySessionRepository: FakeStudySessionRepository(),
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      expect(fakeRestriction.stopCalls, 1);
      expect(await repo.getActiveRestrictionState(), isNull);
      expect(controller.state.recoveryMessage, isNotNull);
      controller.dispose();
    });
  });

  group('Phase 8B Focus Mode Widget Tests', () {
    testWidgets(
        'FocusModeScreen shows unsupported Web banner & profiles responsively',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final webService = WebAppRestrictionService();
      final fakeTimerRepo = FakeStudySessionRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            focusProfileRepositoryProvider.overrideWithValue(repo),
            appRestrictionServiceProvider.overrideWithValue(webService),
            focusStudySessionRepositoryProvider
                .overrideWithValue(fakeTimerRepo),
          ],
          child: const MaterialApp(home: FocusModeScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();

      expect(find.text('External App Blocking Unsupported'), findsOneWidget);
      expect(find.text('Study'), findsOneWidget);
      expect(find.text('Deep Work'), findsOneWidget);
      expect(find.text('Exam Preparation'), findsOneWidget);
    });

    testWidgets(
        'AppSelectionScreen renders empty discovery notice and filters apps',
        (tester) async {
      final webService = WebAppRestrictionService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appRestrictionServiceProvider.overrideWithValue(webService),
          ],
          child: const MaterialApp(
            home: AppSelectionScreen(
              initialBlockedAppIds: ['com.youtube'],
              initialAllowedAppIds: [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('App Discovery Unavailable on This Platform'),
          findsOneWidget);
      expect(find.text('com.youtube'), findsOneWidget);

      // Now test with discovered apps
      final mobileFake = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Android ready',
        ),
        apps: const [
          InstalledAppInfo(
            packageName: 'com.instagram.android',
            appName: 'Instagram',
          ),
          InstalledAppInfo(
            packageName: 'com.android.calculator2',
            appName: 'Calculator',
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appRestrictionServiceProvider.overrideWithValue(mobileFake),
          ],
          child: const MaterialApp(
            home: AppSelectionScreen(
              initialBlockedAppIds: [],
              initialAllowedAppIds: [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Instagram'), findsOneWidget);
      expect(find.text('Calculator'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Insta');
      await tester.pump();
      expect(find.text('Instagram'), findsOneWidget);
      expect(find.text('Calculator'), findsNothing);
    });

    testWidgets(
        'ActiveFocusSessionScreen displays timer, status, and pause/end controls',
        (tester) async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final fakeTimerRepo = FakeStudySessionRepository();
      final fakeRestriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.requiresEntitlement,
          canDiscoverApps: false,
          canBlockApps: false,
          explanation: 'Apple FamilyControls entitlement required.',
        ),
      );

      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: fakeRestriction,
        studySessionRepository: fakeTimerRepo,
        autoInitialize: false,
      );
      await controller.initializeAndRecover();
      await controller.startFocusSession(
        profile: DefaultFocusProfiles.presets().last,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            focusSessionControllerProvider.overrideWith((_) => controller),
          ],
          child: const MaterialApp(home: ActiveFocusSessionScreen()),
        ),
      );
      await tester.pump();

      expect(find.text('Exam Preparation'), findsOneWidget);
      expect(find.text('Strict Mode'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('End Session'), findsOneWidget);
      expect(find.text('Distraction Control Status'), findsOneWidget);
    });
  });

  group('Phase 8D MethodChannel iOS Entitlement Fallback Tests', () {
    test(
        'MethodChannelAppRestrictionService handles requiresEntitlement honestly',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel =
          MethodChannel('com.wovzo.mind_on_track/focus_restrictions');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getCapabilities') {
          return {
            'status': 'requiresEntitlement',
            'canDiscoverApps': false,
            'canBlockApps': false,
            'requiredPermissions': ['com.apple.developer.family-controls'],
            'explanation': 'Apple FamilyControls entitlement required.',
          };
        }
        if (call.method == 'startRestrictions') {
          return {
            'status': 'requiresEntitlement',
            'isEnforced': false,
            'message': 'Entitlement not provisioned.',
          };
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final service = MethodChannelAppRestrictionService();
      final caps = await service.getPlatformCapabilities();
      expect(caps.status, PlatformCapabilityStatus.requiresEntitlement);
      expect(caps.canBlockApps, isFalse);

      final res = await service.startRestrictions(
        sessionId: 's1',
        blockedAppIds: const ['com.example.app'],
        allowedAppIds: const [],
        strictMode: false,
      );
      expect(res.status, RestrictionEnforcementStatus.requiresEntitlement);
      expect(res.isEnforced, isFalse);
    });
  });

  group('Phase 8E State Machine, Mismatches & Recovery Tests', () {
    test('FocusLifecycleTransitions validates allowed & invalid transitions',
        () {
      expect(
        FocusLifecycleTransitions.canTransition(
            FocusLifecyclePhase.idle, FocusLifecyclePhase.preparing),
        isTrue,
      );
      expect(
        FocusLifecycleTransitions.canTransition(
            FocusLifecyclePhase.idle, FocusLifecyclePhase.completed),
        isFalse,
      );
      expect(
        FocusLifecycleTransitions.canTransition(
            FocusLifecyclePhase.paused, FocusLifecyclePhase.resuming),
        isTrue,
      );
      expect(
        FocusLifecycleTransitions.canTransition(
            FocusLifecyclePhase.completed, FocusLifecyclePhase.paused),
        isFalse,
      );
    });

    test('Duplicate start request is rejected without creating a second session',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final restriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Ready',
        ),
      );
      final timerRepo = FakeStudySessionRepository();
      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: restriction,
        studySessionRepository: timerRepo,
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      final profile = DefaultFocusProfiles.presets().last;
      expect(await controller.startFocusSession(profile: profile), isTrue);
      expect(await controller.startFocusSession(profile: profile), isFalse);
      expect(controller.state.errorMessage, contains('already active'));
      expect(restriction.startCalls, 0); // preset has 0 blocked apps
      controller.dispose();
    });

    test('Native status mismatch downgrades phase without faking active',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final restriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Ready',
        ),
        nativeStatusOverride: const RestrictionActivationResult(
          status: RestrictionEnforcementStatus.error,
          isEnforced: false,
          message: 'Service died immediately.',
        ),
      );
      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: restriction,
        studySessionRepository: FakeStudySessionRepository(),
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      final profile = DefaultFocusProfiles.presets().last.copyWith(
        blockedAppIds: const ['com.android.chrome'],
      );
      expect(await controller.startFocusSession(profile: profile), isTrue);
      expect(controller.state.lifecyclePhase,
          FocusLifecyclePhase.restrictionFailed);
      expect(controller.state.hasActiveSession, isTrue);
      controller.dispose();
    });

    test('Pause failure triggers fallback recovery & resume failure keeps timer',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final restriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Ready',
        ),
        throwOnPause: true,
        throwOnResume: true,
      );
      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: restriction,
        studySessionRepository: FakeStudySessionRepository(),
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      final profile = DefaultFocusProfiles.presets().last.copyWith(
        blockedAppIds: const ['com.android.chrome'],
      );
      await controller.startFocusSession(profile: profile);
      await controller.pauseFocusSession();
      expect(controller.state.lifecyclePhase, FocusLifecyclePhase.paused);
      expect(restriction.recoverCalls, 1);
      expect(restriction.stopCalls, 1);

      await controller.resumeFocusSession();
      expect(controller.state.lifecyclePhase,
          FocusLifecyclePhase.restrictionFailed);
      expect(controller.state.activeSession?.isPaused, isFalse);
      controller.dispose();
    });

    test(
        'Natural completion auto-ends session idempotently and clears restrictions',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final restriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Ready',
        ),
      );
      final timerRepo = FakeStudySessionRepository();
      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: restriction,
        studySessionRepository: timerRepo,
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      // Start with a backdated session whose target duration already elapsed
      final pastStart = DateTime.now().subtract(const Duration(minutes: 30));
      timerRepo._active = StudySession(
        id: 'session-complete',
        title: 'Pomodoro',
        startTime: pastStart,
        lastResumedAt: pastStart,
        durationMinutes: 0,
        isCompleted: false,
        isPaused: false,
        studyMode: 'Pomodoro',
        targetDurationSeconds: 1500,
      );
      await controller.initializeAndRecover();
      controller.recalculateFromTimestamps();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(timerRepo.ended, isTrue);
      expect(controller.state.lifecyclePhase, FocusLifecyclePhase.completed);
      expect(await controller.endFocusSession(), isTrue);
      controller.dispose();
    });

    test(
        'Startup recovery clears stale native-only restrictions & handles mismatch',
        () async {
      final repo = FocusProfileRepositoryImpl(FocusProfileLocalDataSource());
      final restriction = FakeAppRestrictionService(
        capabilities: const FocusPlatformCapabilities(
          status: PlatformCapabilityStatus.supportedWithLimitations,
          canDiscoverApps: true,
          canBlockApps: true,
          explanation: 'Ready',
        ),
        nativeStatusOverride: const RestrictionActivationResult(
          status: RestrictionEnforcementStatus.active,
          isEnforced: true,
          message: 'Orphan native service running',
        ),
      );
      final controller = FocusSessionController(
        profileRepository: repo,
        restrictionService: restriction,
        studySessionRepository: FakeStudySessionRepository(),
        autoInitialize: false,
      );
      await controller.initializeAndRecover();

      expect(restriction.recoverCalls, 1);
      expect(restriction.stopCalls, 1);
      expect(controller.state.lifecyclePhase, FocusLifecyclePhase.idle);
      expect(controller.state.recoveryMessage, isNotNull);
      controller.dispose();
    });
  });
}
