import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mind_on_track/features/camera/data/repositories/web_presence_repository.dart';
import 'package:mind_on_track/features/camera/domain/entities/camera_state.dart';
import 'package:mind_on_track/features/camera/domain/entities/presence_event.dart';
import 'package:mind_on_track/features/camera/domain/entities/presence_state.dart';
import 'package:mind_on_track/features/camera/domain/repositories/presence_detection_repository.dart';
import 'package:mind_on_track/features/camera/presentation/providers/presence_detection_provider.dart';

class FakePresenceDetectionRepository implements PresenceDetectionRepository {
  @override
  final bool isSupportedOnPlatform;

  int initializeCalls = 0;
  int disposeCalls = 0;
  bool throwOnInitialize = false;

  FakePresenceDetectionRepository({this.isSupportedOnPlatform = true});

  @override
  Future<void> initialize(PresenceConfig config) async {
    initializeCalls++;
    if (throwOnInitialize) {
      throw Exception('Simulated detector init failure');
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
  Future<void> dispose() async {
    disposeCalls++;
  }
}

void main() {
  group('Phase 9B PresenceDetectionController Engine Tests', () {
    test('Initial state is stopped and not opted-in', () {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(repo);
      expect(controller.state.status, PresenceStatus.stopped);
      expect(controller.state.isOptedIn, isFalse);
      expect(controller.state.events, isEmpty);
      controller.dispose();
      expect(repo.disposeCalls, 1);
    });

    test('Opt-in false keeps detection stopped without initializing detector',
        () async {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(repo);
      await controller.startDetection(sessionId: 's1', isOptedIn: false);
      expect(controller.state.status, PresenceStatus.stopped);
      expect(repo.initializeCalls, 0);
      controller.dispose();
    });

    test('Face detected, grace period, away transition, and return', () async {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(
        repo,
        config: const PresenceConfig(
          samplingIntervalMs: 1500,
          absenceGracePeriodSeconds: 10,
        ),
      );
      final t0 = DateTime.utc(2026, 12, 3, 10, 0, 0);

      await controller.startDetection(sessionId: 's1', now: t0);
      expect(controller.state.status, PresenceStatus.initializing);
      expect(controller.state.events.single.type,
          PresenceEventType.detectionStarted);

      // First valid face detection -> Present + userDetected
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: true,
        faceCount: 2, // multiple faces still treated as presence only
        timestamp: t0.add(const Duration(seconds: 2)),
      ));
      expect(controller.state.status, PresenceStatus.present);
      expect(controller.state.events.last.type, PresenceEventType.userDetected);

      // Repeated face detections do not emit duplicate userDetected events
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: true,
        faceCount: 1,
        timestamp: t0.add(const Duration(seconds: 4)),
      ));
      expect(
        controller.state.events
            .where((e) => e.type == PresenceEventType.userDetected)
            .length,
        1,
      );

      // Brief missed frames (< 10s grace period) keep status Present
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: t0.add(const Duration(seconds: 6)),
      ));
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: t0.add(const Duration(seconds: 12)),
      ));
      expect(controller.state.status, PresenceStatus.present);

      // After >= 10s grace period -> Away + userAway once
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: t0.add(const Duration(seconds: 16)),
      ));
      expect(controller.state.status, PresenceStatus.away);
      expect(controller.state.events.last.type, PresenceEventType.userAway);

      // Repeated empty frames do not emit duplicate userAway events
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: t0.add(const Duration(seconds: 20)),
      ));
      expect(
        controller.state.events
            .where((e) => e.type == PresenceEventType.userAway)
            .length,
        1,
      );

      // Returning after Away -> Present + userReturned
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: true,
        faceCount: 1,
        timestamp: t0.add(const Duration(seconds: 25)),
      ));
      expect(controller.state.status, PresenceStatus.present);
      expect(controller.state.events.last.type, PresenceEventType.userReturned);

      controller.dispose();
    });

    test('Throttling skips rapid frames and allows samples after interval',
        () async {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(
        repo,
        config: const PresenceConfig(samplingIntervalMs: 1500),
      );
      final t0 = DateTime.utc(2026, 12, 3, 10, 0, 0);
      await controller.startDetection(sessionId: 's-throttle', now: t0);

      final ran1 = await controller.runThrottledSample(
        t0.add(const Duration(milliseconds: 100)),
        () async => PresenceDetectionResult(
          faceDetected: true,
          faceCount: 1,
          timestamp: t0.add(const Duration(milliseconds: 100)),
        ),
      );
      expect(ran1, isTrue);

      // Within 1500ms -> skipped
      final ran2 = await controller.runThrottledSample(
        t0.add(const Duration(milliseconds: 900)),
        () async => PresenceDetectionResult(
          faceDetected: false,
          faceCount: 0,
          timestamp: t0.add(const Duration(milliseconds: 900)),
        ),
      );
      expect(ran2, isFalse);

      // >= 1500ms -> allowed
      final ran3 = await controller.runThrottledSample(
        t0.add(const Duration(milliseconds: 1700)),
        () async => PresenceDetectionResult(
          faceDetected: true,
          faceCount: 1,
          timestamp: t0.add(const Duration(milliseconds: 1700)),
        ),
      );
      expect(ran3, isTrue);
      controller.dispose();
    });

    test('Concurrent frame processing is prevented while a sample is in flight',
        () async {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(
        repo,
        config: const PresenceConfig(samplingIntervalMs: 0),
      );
      final t0 = DateTime.utc(2026, 12, 3, 10, 0, 0);
      await controller.startDetection(sessionId: 's-conc', now: t0);

      final completer = Completer<PresenceDetectionResult>();
      final firstFuture = controller.runThrottledSample(
        t0.add(const Duration(seconds: 1)),
        () => completer.future,
      );

      final secondRan = await controller.runThrottledSample(
        t0.add(const Duration(seconds: 2)),
        () async => PresenceDetectionResult(
          faceDetected: false,
          faceCount: 0,
          timestamp: t0.add(const Duration(seconds: 2)),
        ),
      );
      expect(secondRan, isFalse);

      completer.complete(PresenceDetectionResult(
        faceDetected: true,
        faceCount: 1,
        timestamp: t0.add(const Duration(seconds: 1)),
      ));
      expect(await firstFuture, isTrue);
      controller.dispose();
    });

    test('Late detection result from previous generation is ignored', () async {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(repo);
      final t0 = DateTime.utc(2026, 12, 3, 10, 0, 0);
      await controller.startDetection(sessionId: 's-late', now: t0);
      final oldGen = controller.currentGeneration;

      await controller.pauseDetection(now: t0.add(const Duration(seconds: 2)));
      expect(controller.state.status, PresenceStatus.detectionPaused);

      // Late result from oldGen must NOT overwrite detectionPaused
      controller.processDetectionResult(
        PresenceDetectionResult(
          faceDetected: true,
          faceCount: 1,
          timestamp: t0.add(const Duration(seconds: 3)),
        ),
        generation: oldGen,
      );
      expect(controller.state.status, PresenceStatus.detectionPaused);
      controller.dispose();
    });

    test(
        'Lifecycle pause/resume, permission denial, camera unavailable, and stop',
        () async {
      final repo = FakePresenceDetectionRepository();
      final controller = PresenceDetectionController(repo);
      final t0 = DateTime.utc(2026, 12, 3, 10, 0, 0);
      await controller.startDetection(sessionId: 's-life', now: t0);

      // Camera paused by lifecycle -> detectionPaused (never Away)
      await controller.handleCameraStateChange(
        const FocusCameraState(status: FocusCameraStatus.pausedByLifecycle),
        now: t0.add(const Duration(seconds: 5)),
      );
      expect(controller.state.status, PresenceStatus.detectionPaused);
      expect(
          controller.state.events.last.type, PresenceEventType.detectionPaused);

      // Resume when opted in and session active -> initializing + detectionResumed
      await controller.resumeDetection(
        isSessionActive: true,
        now: t0.add(const Duration(seconds: 10)),
      );
      expect(controller.state.status, PresenceStatus.initializing);
      expect(controller.state.events.last.type,
          PresenceEventType.detectionResumed);

      // Camera unavailable -> cameraUnavailable (never Away)
      await controller.handleCameraStateChange(
        const FocusCameraState(
          status: FocusCameraStatus.unavailable,
          errorMessage: 'No camera hardware',
        ),
        now: t0.add(const Duration(seconds: 15)),
      );
      expect(controller.state.status, PresenceStatus.cameraUnavailable);

      // Permission denied / revoked -> permissionDenied (never Away)
      await controller.handleCameraStateChange(
        const FocusCameraState(status: FocusCameraStatus.permissionDenied),
        now: t0.add(const Duration(seconds: 20)),
      );
      expect(controller.state.status, PresenceStatus.permissionDenied);

      // Stop -> stopped + disposal
      await controller.stopDetection(now: t0.add(const Duration(seconds: 25)));
      expect(controller.state.status, PresenceStatus.stopped);
      expect(repo.disposeCalls, 1);
      controller.dispose();
    });

    test('Web repository reports detectionUnavailable honestly', () async {
      final webRepo = WebPresenceRepository();
      expect(webRepo.isSupportedOnPlatform, isFalse);

      final controller = PresenceDetectionController(webRepo);
      await controller.startDetection(sessionId: 's-web');
      expect(controller.state.status, PresenceStatus.detectionUnavailable);
      controller.dispose();
    });

    test('Detector initialization failure sets error state safely', () async {
      final repo = FakePresenceDetectionRepository()..throwOnInitialize = true;
      final controller = PresenceDetectionController(repo);
      await controller.startDetection(sessionId: 's-err');
      expect(controller.state.status, PresenceStatus.error);
      expect(controller.state.events.last.type,
          PresenceEventType.detectionError);
      controller.dispose();
    });
  });
}
