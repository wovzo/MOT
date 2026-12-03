import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_on_track/features/camera/data/datasources/presence_event_local_store.dart';
import 'package:mind_on_track/features/camera/domain/entities/presence_event.dart';
import 'package:mind_on_track/features/camera/domain/entities/presence_state.dart';
import 'package:mind_on_track/features/camera/domain/repositories/presence_detection_repository.dart';
import 'package:mind_on_track/features/camera/domain/services/presence_duration_calculator.dart';
import 'package:mind_on_track/features/camera/presentation/providers/presence_detection_provider.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';

class _FakeDetectorRepo implements PresenceDetectionRepository {
  @override
  bool get isSupportedOnPlatform => true;

  @override
  Future<void> initialize(PresenceConfig config) async {}

  @override
  Future<PresenceDetectionResult> processCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) async =>
      PresenceDetectionResult(
        faceDetected: true,
        faceCount: 1,
        timestamp: DateTime.now(),
      );

  @override
  Future<void> dispose() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final calc = PresenceDurationCalculator();
  final base = DateTime.utc(2026, 12, 3, 12, 0, 0);

  PresenceEvent ev(
    String id,
    PresenceEventType type,
    int offsetSec, {
    String label = '',
    Map<String, dynamic>? meta,
  }) {
    return PresenceEvent(
      id: id,
      sessionId: 's1',
      type: type,
      timestamp: base.add(Duration(seconds: offsetSec)),
      stateLabel: label.isEmpty ? type.name : label,
      metadata: meta,
    );
  }

  group('Phase 9C Duration Calculation & Invariants', () {
    test('1. Entire session Present', () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 600)),
        events: [
          ev('1', PresenceEventType.userDetected, 0),
        ],
      );
      expect(summary.totalSessionSeconds, 600);
      expect(summary.estimatedPresentSeconds, 600);
      expect(summary.estimatedAwaySeconds, 0);
      expect(summary.unverifiedSeconds, 0);
      expect(summary.presencePercentage, 100.0);
    });

    test('2 & 3. Present -> Away -> Present transitions and counts', () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 100)),
        events: [
          ev('1', PresenceEventType.userDetected, 0),
          ev('2', PresenceEventType.userAway, 60),
          ev('3', PresenceEventType.userReturned, 80),
        ],
      );
      expect(summary.estimatedPresentSeconds, 80);
      expect(summary.estimatedAwaySeconds, 20);
      expect(summary.awayCount, 1);
      expect(summary.returnCount, 1);
      expect(summary.presencePercentage, 80.0);
    });

    test('4. Grace-period boundary in controller before Away interval starts',
        () async {
      final store = PresenceEventLocalStore();
      final controller = PresenceDetectionController(
        _FakeDetectorRepo(),
        localStore: store,
        config: const PresenceConfig(absenceGracePeriodSeconds: 10),
      );
      await controller.startDetection(sessionId: 's-grace', now: base);
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: true,
        faceCount: 1,
        timestamp: base.add(const Duration(seconds: 1)),
      ));
      // 9s missing -> still Present
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: base.add(const Duration(seconds: 2)),
      ));
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: base.add(const Duration(seconds: 11)),
      ));
      expect(controller.state.status, PresenceStatus.present);

      // 10s missing -> transitions to Away
      controller.processDetectionResult(PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: base.add(const Duration(seconds: 12)),
      ));
      expect(controller.state.status, PresenceStatus.away);
      controller.dispose();
    });

    test('5 & 6. Camera unavailable & permission denied intervals are Unverified',
        () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 100)),
        events: [
          ev('1', PresenceEventType.userDetected, 0),
          ev('2', PresenceEventType.cameraUnavailable, 40),
          ev('3', PresenceEventType.detectionError, 70, label: 'permissionDenied'),
        ],
      );
      expect(summary.estimatedPresentSeconds, 40);
      expect(summary.unverifiedSeconds, 60);
      expect(summary.estimatedAwaySeconds, 0);
      expect(summary.detectionAvailableSeconds, 40);
      expect(summary.presencePercentage, 100.0);
    });

    test('7. Lifecycle pause and resume classify gap as Unverified', () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 90)),
        events: [
          ev('1', PresenceEventType.userDetected, 0),
          ev('2', PresenceEventType.detectionPaused, 30),
          ev('3', PresenceEventType.userDetected, 60),
        ],
      );
      expect(summary.estimatedPresentSeconds, 60);
      expect(summary.unverifiedSeconds, 30);
      expect(summary.pausedSeconds, 0);
    });

    test('8. Timer pause and resume exclude pausedSeconds from active buckets',
        () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 120)),
        events: [
          ev('1', PresenceEventType.userDetected, 0),
          ev('2', PresenceEventType.detectionPaused, 40,
              label: 'timer_paused', meta: const {'reason': 'timer_paused'}),
          ev('3', PresenceEventType.userDetected, 70),
        ],
      );
      expect(summary.totalSessionSeconds, 120);
      expect(summary.pausedSeconds, 30);
      expect(summary.estimatedPresentSeconds, 90);
      expect(summary.unverifiedSeconds, 0);
      expect(
        summary.estimatedPresentSeconds +
            summary.estimatedAwaySeconds +
            summary.unverifiedSeconds,
        summary.totalSessionSeconds - summary.pausedSeconds,
      );
    });

    test('11, 12 & 17. Duplicate events, out-of-order timestamps & reconciliation',
        () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(milliseconds: 10500)),
        events: [
          ev('3', PresenceEventType.userAway, 6), // out-of-order
          ev('1', PresenceEventType.userDetected, 1),
          ev('1', PresenceEventType.userDetected, 1), // duplicate id
          ev('2', PresenceEventType.userDetected, 2), // duplicate consecutive
        ],
      );
      expect(summary.estimatedPresentSeconds, greaterThanOrEqualTo(0));
      expect(summary.estimatedAwaySeconds, greaterThanOrEqualTo(0));
      expect(summary.unverifiedSeconds, greaterThanOrEqualTo(0));
      expect(
        summary.estimatedPresentSeconds +
            summary.estimatedAwaySeconds +
            summary.unverifiedSeconds,
        summary.totalSessionSeconds - summary.pausedSeconds,
      );
    });

    test('15 & 16. Zero detection availability returns null presencePercentage',
        () {
      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 60)),
        events: [
          ev('1', PresenceEventType.cameraUnavailable, 0),
        ],
      );
      expect(summary.detectionAvailableSeconds, 0);
      expect(summary.unverifiedSeconds, 60);
      expect(summary.presencePercentage, isNull);
    });
  });

  group('Phase 9C Local Store, Recovery & Finalization', () {
    test('9. App termination and recovery marks gap strictly Unverified',
        () async {
      final store = PresenceEventLocalStore();
      await store.appendEvent(ev('1', PresenceEventType.userDetected, 0));
      await store.saveRecoverableState(
        RecoverablePresenceState(
          sessionId: 's1',
          sessionStartedAt: base,
          lastHeartbeatAt: base.add(const Duration(seconds: 45)),
          lastKnownStatus: 'present',
          isOptedIn: true,
        ),
      );

      final activeStudy = StudySession(
        id: 's1',
        title: 'Study',
        startTime: base,
        durationMinutes: 0,
        isCompleted: false,
      );

      final recovery = await store.recoverInterruptedSession(
        activeStudySession: activeStudy,
        now: base.add(const Duration(seconds: 120)),
      );
      expect(recovery.recoveredInterruptedSession, isTrue);

      final summary = calc.calculate(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 120)),
        events: recovery.events,
      );
      expect(summary.estimatedPresentSeconds, 45);
      expect(summary.unverifiedSeconds, 75);
      expect(summary.estimatedAwaySeconds, 0);
    });

    test('10, 13, 14 & 18. Deduplication, completion, cancellation & immutability',
        () async {
      final store = PresenceEventLocalStore();
      expect(
          await store.appendEvent(ev('1', PresenceEventType.userDetected, 0)),
          isTrue);
      // Duplicate ID rejected
      expect(
          await store.appendEvent(ev('1', PresenceEventType.userDetected, 0)),
          isFalse);
      // Duplicate consecutive type/label rejected
      expect(
          await store.appendEvent(ev('2', PresenceEventType.userDetected, 5)),
          isFalse);

      final finalized = await store.finalizeSession(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 50)),
      );
      expect(finalized.isFinalized, isTrue);
      expect(finalized.isCancelled, isFalse);

      // Late event after finalization is rejected and summary stays immutable
      expect(
          await store.appendEvent(ev('3', PresenceEventType.userAway, 20)),
          isFalse);
      final repeat = await store.finalizeSession(
        sessionId: 's1',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 200)),
      );
      expect(repeat.totalSessionSeconds, 50);

      // Cancelled session test
      await store.appendEvent(
        PresenceEvent(
          id: 'c1',
          sessionId: 's-cancel',
          type: PresenceEventType.userDetected,
          timestamp: base,
          stateLabel: 'present',
        ),
      );
      final cancelledSummary = await store.finalizeSession(
        sessionId: 's-cancel',
        sessionStart: base,
        sessionEnd: base.add(const Duration(seconds: 30)),
        isCancelled: true,
      );
      expect(cancelledSummary.isFinalized, isTrue);
      expect(cancelledSummary.isCancelled, isTrue);
    });
  });
}
