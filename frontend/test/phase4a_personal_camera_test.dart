import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/features/camera/domain/entities/camera_state.dart';
import 'package:mind_on_track/features/camera/domain/repositories/camera_repository.dart';
import 'package:mind_on_track/features/camera/presentation/providers/camera_controller_provider.dart';
import 'package:mind_on_track/features/camera/presentation/widgets/camera_controls_widget.dart';
import 'package:mind_on_track/features/camera/presentation/widgets/camera_preview_widget.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';
import 'package:mind_on_track/features/timer/data/repositories/study_session_repository.dart';
import 'package:mind_on_track/features/timer/presentation/screens/timer_screen.dart';

class _FakeCameraController extends Fake implements CameraController {
  bool disposed = false;
  @override
  Future<void> dispose() async {
    disposed = true;
  }
}

class _FakeCameraRepository implements CameraRepository {
  CameraPermissionStatus permissionToReturn;
  bool shouldFailInit;
  bool canSwitch;
  bool settingsOpened = false;
  int initCalls = 0;
  int disposeCalls = 0;
  final List<_FakeCameraController> createdControllers = [];

  _FakeCameraRepository({
    this.permissionToReturn = CameraPermissionStatus.granted,
    this.shouldFailInit = false,
    this.canSwitch = true,
  });

  @override
  Future<CameraPermissionStatus> checkAndRequestPermission() async =>
      permissionToReturn;

  @override
  Future<bool> openSystemSettings() async {
    settingsOpened = true;
    return true;
  }

  @override
  Future<CameraInitResult> initializeCamera({
    required CameraLensOption preferredLens,
  }) async {
    initCalls++;
    if (shouldFailInit) {
      throw CameraFailureException('Hardware initialization failed');
    }
    final ctrl = _FakeCameraController();
    createdControllers.add(ctrl);
    return CameraInitResult(
      controller: ctrl,
      activeLens: preferredLens,
      canSwitchCamera: canSwitch,
    );
  }

  @override
  Future<void> disposeController(CameraController? controller) async {
    if (controller != null) {
      disposeCalls++;
      await controller.dispose();
    }
  }
}

class _FakeTimerRepo extends StudySessionRepository {
  _FakeTimerRepo() : super(NetworkClient());
  @override
  Future<StudySession?> getActiveSession() async => null;
  @override
  Future<List<StudySession>> getStudySessions() async => [];
  @override
  Future<List<SubjectStudyTotal>> getSubjectTotals() async => [];
  @override
  Future<SyncFlushResult> flushPendingSync() async =>
      const SyncFlushResult(syncedCount: 0, remainingCount: 0);
  @override
  Future<int> getPendingSyncCount() async => 0;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FocusCameraNotifier Unit Tests', () {
    test('starts disabled by default', () {
      final repo = _FakeCameraRepository();
      final notifier = FocusCameraNotifier(repo);

      expect(notifier.state.status, FocusCameraStatus.disabled);
      expect(notifier.state.isEnabled, isFalse);
      expect(notifier.state.wasEnabledInSession, isFalse);
      notifier.dispose();
    });

    test('handles permission denied gracefully', () async {
      final repo = _FakeCameraRepository(
        permissionToReturn: CameraPermissionStatus.denied,
      );
      final notifier = FocusCameraNotifier(repo);

      await notifier.enableCamera();

      expect(notifier.state.status, FocusCameraStatus.permissionDenied);
      expect(notifier.state.isEnabled, isFalse);
      expect(repo.initCalls, 0);
      notifier.dispose();
    });

    test('handles permanently denied permission and opens settings', () async {
      final repo = _FakeCameraRepository(
        permissionToReturn: CameraPermissionStatus.permanentlyDenied,
      );
      final notifier = FocusCameraNotifier(repo);

      await notifier.enableCamera();
      await notifier.openSettings();

      expect(
          notifier.state.status, FocusCameraStatus.permissionPermanentlyDenied);
      expect(repo.settingsOpened, isTrue);
      notifier.dispose();
    });

    test('handles unsupported platform (e.g. insecure web origin)', () async {
      final repo = _FakeCameraRepository(
        permissionToReturn: CameraPermissionStatus.unsupported,
      );
      final notifier = FocusCameraNotifier(repo);

      await notifier.enableCamera();

      expect(notifier.state.status, FocusCameraStatus.unavailable);
      notifier.dispose();
    });

    test('enable, disable, and switch camera manage controller disposal',
        () async {
      final repo = _FakeCameraRepository(canSwitch: true);
      final notifier = FocusCameraNotifier(repo);

      await notifier.enableCamera();
      expect(notifier.state.status, FocusCameraStatus.active);
      expect(notifier.state.activeLens, CameraLensOption.front);
      expect(notifier.state.wasEnabledInSession, isTrue);

      await notifier.switchCamera();
      expect(notifier.state.status, FocusCameraStatus.active);
      expect(notifier.state.activeLens, CameraLensOption.back);
      expect(repo.createdControllers.length, 2);
      expect(repo.createdControllers[0].disposed, isTrue);

      await notifier.disableCamera();
      expect(notifier.state.status, FocusCameraStatus.disabled);
      expect(repo.createdControllers[1].disposed, isTrue);
      notifier.dispose();
    });

    test('handles initialization failure without crashing', () async {
      final repo = _FakeCameraRepository(shouldFailInit: true);
      final notifier = FocusCameraNotifier(repo);

      await notifier.enableCamera();

      expect(notifier.state.status, FocusCameraStatus.error);
      expect(notifier.state.errorMessage, contains('Hardware initialization'));
      notifier.dispose();
    });

    test('background lifecycle pauses camera and disposes controller',
        () async {
      final repo = _FakeCameraRepository();
      final notifier = FocusCameraNotifier(repo);

      await notifier.enableCamera();
      await notifier.handleAppLifecycleState(AppLifecycleState.paused);

      expect(notifier.state.status, FocusCameraStatus.pausedByLifecycle);
      expect(repo.createdControllers[0].disposed, isTrue);
      notifier.dispose();
    });
  });

  group('Camera Widget & TimerScreen Integration Tests', () {
    testWidgets('CameraPreviewWidget renders disabled, denied, and active states',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CameraPreviewWidget(
                  cameraState: const FocusCameraState(),
                  onToggleExpand: () {},
                  onEnableCamera: () {},
                  onOpenSettings: () {},
                ),
                CameraPreviewWidget(
                  cameraState: const FocusCameraState(
                    status: FocusCameraStatus.permissionDenied,
                  ),
                  onToggleExpand: () {},
                  onEnableCamera: () {},
                  onOpenSettings: () {},
                ),
                CameraPreviewWidget(
                  cameraState: FocusCameraState(
                    status: FocusCameraStatus.active,
                    controller: _FakeCameraController(),
                  ),
                  previewOverride: const ColoredBox(color: Colors.teal),
                  onToggleExpand: () {},
                  onEnableCamera: () {},
                  onOpenSettings: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Personal Focus Camera is OFF'), findsOneWidget);
      expect(find.text('Camera permission denied'), findsOneWidget);
      expect(find.text('LOCAL PREVIEW'), findsOneWidget);
    });

    testWidgets('CameraControlsWidget shows switch button only when active',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CameraControlsWidget(
              cameraState: const FocusCameraState(
                status: FocusCameraStatus.active,
                canSwitchCamera: true,
              ),
              onToggleCamera: () {},
              onSwitchCamera: () {},
            ),
          ),
        ),
      );

      expect(find.text('Camera ON'), findsOneWidget);
      expect(find.byKey(const Key('focusCameraSwitchButton')), findsOneWidget);
    });

    testWidgets(
        'TimerScreen remains functional when camera permission is denied',
        (tester) async {
      final repo = _FakeCameraRepository(
        permissionToReturn: CameraPermissionStatus.denied,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cameraRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: TimerScreen(repository: _FakeTimerRepo()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Personal Focus Camera'), findsOneWidget);
      expect(find.text('Personal Focus Camera is OFF'), findsOneWidget);
      expect(find.text('START FOCUS'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('focusCameraToggleButton')));
      await tester.tap(find.byKey(const Key('focusCameraToggleButton')));
      await tester.pumpAndSettle();

      expect(find.text('Camera permission denied'), findsOneWidget);
      expect(find.text('START FOCUS'), findsOneWidget);
    });
  });
}
