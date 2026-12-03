import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../data/datasources/presence_event_local_store.dart';
import '../../data/repositories/mlkit_presence_repository.dart';
import '../../data/repositories/web_presence_repository.dart';
import '../../domain/entities/camera_state.dart';
import '../../domain/entities/presence_event.dart';
import '../../domain/entities/presence_session_summary.dart';
import '../../domain/entities/presence_state.dart';
import '../../domain/repositories/presence_detection_repository.dart';
import '../../domain/services/presence_duration_calculator.dart';

final presenceEventLocalStoreProvider = Provider<PresenceEventLocalStore>((ref) {
  return PresenceEventLocalStore();
});

final presenceDetectionRepositoryProvider =
    Provider<PresenceDetectionRepository>((ref) {
  if (kIsWeb) {
    return WebPresenceRepository();
  }
  return MlKitPresenceRepository();
});

final presenceDetectionProvider = StateNotifierProvider<
    PresenceDetectionController, PresenceControllerState>((ref) {
  return PresenceDetectionController(
    ref.watch(presenceDetectionRepositoryProvider),
    localStore: ref.watch(presenceEventLocalStoreProvider),
  );
});

class PresenceDetectionController extends StateNotifier<PresenceControllerState> {
  final PresenceDetectionRepository _repository;
  final PresenceEventLocalStore _localStore;
  final PresenceDurationCalculator _calculator;

  bool _isProcessingFrame = false;
  int _generation = 0;
  int _eventCounter = 0;
  CameraController? _attachedController;
  DateTime? _sessionStartedAt;
  PresenceSessionSummary? _lastFinalizedSummary;

  PresenceDetectionController(
    this._repository, {
    PresenceEventLocalStore? localStore,
    PresenceDurationCalculator? calculator,
    PresenceConfig config = const PresenceConfig(),
  })  : _localStore = localStore ?? PresenceEventLocalStore(),
        _calculator = calculator ?? PresenceDurationCalculator(),
        super(PresenceControllerState(config: config));

  PresenceSessionSummary? get lastFinalizedSummary => _lastFinalizedSummary;

  Future<bool?> getStoredPrivacyConsent() => _localStore.getPrivacyConsent();

  Future<void> savePrivacyConsent(bool optedIn) =>
      _localStore.savePrivacyConsent(optedIn);

  void setOptedIn(bool optedIn) {
    state = state.copyWith(isOptedIn: optedIn);
  }

  @override
  void dispose() {
    _generation++;
    unawaited(_stopStreamIfAttached());
    unawaited(_repository.dispose());
    super.dispose();
  }

  Future<void> startDetection({
    required String sessionId,
    CameraController? cameraController,
    bool isOptedIn = true,
    PresenceConfig? config,
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final activeConfig = config ?? state.config;
    if (!isOptedIn) {
      state = PresenceControllerState(
        status: PresenceStatus.stopped,
        sessionId: sessionId,
        isOptedIn: false,
        config: activeConfig,
      );
      return;
    }

    _generation++;
    final currentGen = _generation;
    _sessionStartedAt = ts;
    _lastFinalizedSummary = null;

    if (!_repository.isSupportedOnPlatform) {
      final events = _appendEventIfNotDuplicate(
        const [],
        sessionId: sessionId,
        type: PresenceEventType.cameraUnavailable,
        timestamp: ts,
        stateLabel: PresenceStatus.detectionUnavailable.name,
      );
      state = PresenceControllerState(
        status: PresenceStatus.detectionUnavailable,
        sessionId: sessionId,
        isOptedIn: true,
        isStreaming: false,
        events: events,
        errorMessage:
            'On-device presence detection is unavailable on this platform.',
        config: activeConfig,
      );
      unawaited(_persistSessionProgress(ts));
      return;
    }

    state = PresenceControllerState(
      status: PresenceStatus.initializing,
      sessionId: sessionId,
      isOptedIn: true,
      isStreaming: false,
      config: activeConfig,
    );

    try {
      await _repository.initialize(activeConfig);
      if (!mounted || currentGen != _generation) return;

      final events = _appendEventIfNotDuplicate(
        const [],
        sessionId: sessionId,
        type: PresenceEventType.detectionStarted,
        timestamp: ts,
        stateLabel: PresenceStatus.initializing.name,
      );

      state = state.copyWith(
        status: PresenceStatus.initializing,
        events: events,
        clearErrorMessage: true,
      );

      if (cameraController != null) {
        await attachCameraController(cameraController);
      }
    } catch (e) {
      if (!mounted || currentGen != _generation) return;
      final events = _appendEventIfNotDuplicate(
        state.events,
        sessionId: sessionId,
        type: PresenceEventType.detectionError,
        timestamp: ts,
        stateLabel: PresenceStatus.error.name,
        metadata: {'reason': e.toString()},
      );
      state = state.copyWith(
        status: PresenceStatus.error,
        isStreaming: false,
        events: events,
        errorMessage: 'Presence detector initialization failed: $e',
      );
    }
  }

  Future<void> attachCameraController(CameraController controller) async {
    if (!_repository.isSupportedOnPlatform || !state.isOptedIn) return;
    if (state.status == PresenceStatus.stopped ||
        state.status == PresenceStatus.detectionPaused) {
      return;
    }

    await _stopStreamIfAttached();
    _attachedController = controller;

    final gen = _generation;
    try {
      await controller.startImageStream((CameraImage image) {
        unawaited(_onCameraImage(
          image,
          generation: gen,
          sensorOrientation: controller.description.sensorOrientation,
          lensDirection: controller.description.lensDirection,
        ));
      });
      if (mounted && gen == _generation) {
        state = state.copyWith(isStreaming: true);
      }
    } catch (e) {
      if (!mounted || gen != _generation) return;
      final events = _appendEventIfNotDuplicate(
        state.events,
        sessionId: state.sessionId ?? '',
        type: PresenceEventType.detectionError,
        timestamp: DateTime.now(),
        stateLabel: PresenceStatus.error.name,
        metadata: {'reason': e.toString()},
      );
      state = state.copyWith(
        status: PresenceStatus.error,
        isStreaming: false,
        events: events,
        errorMessage: 'Failed to start camera image stream: $e',
      );
    }
  }

  Future<void> _onCameraImage(
    CameraImage image, {
    required int generation,
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
    DateTime? now,
  }) async {
    if (!mounted || generation != _generation) return;
    if (_isProcessingFrame) return;
    if (!state.isActiveForVerification) return;

    final ts = now ?? DateTime.now();
    if (state.lastSampleAt != null) {
      final elapsedMs = ts.difference(state.lastSampleAt!).inMilliseconds;
      if (elapsedMs < state.config.samplingIntervalMs) return;
    }

    _isProcessingFrame = true;
    state = state.copyWith(lastSampleAt: ts);

    try {
      final result = await _repository.processCameraImage(
        image,
        sensorOrientation: sensorOrientation,
        lensDirection: lensDirection,
      );
      if (!mounted || generation != _generation) return;
      processDetectionResult(result, generation: generation);
    } catch (e) {
      if (!mounted || generation != _generation) return;
      final events = _appendEventIfNotDuplicate(
        state.events,
        sessionId: state.sessionId ?? '',
        type: PresenceEventType.detectionError,
        timestamp: ts,
        stateLabel: PresenceStatus.error.name,
        metadata: {'reason': e.toString()},
      );
      state = state.copyWith(
        status: PresenceStatus.error,
        events: events,
        errorMessage: e.toString(),
      );
    } finally {
      _isProcessingFrame = false;
    }
  }

  /// Evaluates a detection result using timestamp-based grace period and
  /// generation guard (also directly callable with synthetic results in tests).
  void processDetectionResult(
    PresenceDetectionResult result, {
    int? generation,
  }) {
    if (generation != null && generation != _generation) return;
    if (!state.isActiveForVerification) return;

    final ts = result.timestamp;
    final sessionId = state.sessionId ?? '';

    if (result.errorMessage != null) {
      final events = _appendEventIfNotDuplicate(
        state.events,
        sessionId: sessionId,
        type: PresenceEventType.detectionError,
        timestamp: ts,
        stateLabel: PresenceStatus.error.name,
        metadata: {'reason': result.errorMessage},
      );
      state = state.copyWith(
        status: PresenceStatus.error,
        events: events,
        errorMessage: result.errorMessage,
      );
      return;
    }

    if (result.faceDetected) {
      final wasAway = state.status == PresenceStatus.away;
      final wasInitializing = state.status == PresenceStatus.initializing;

      var events = state.events;
      if (wasAway) {
        events = _appendEventIfNotDuplicate(
          events,
          sessionId: sessionId,
          type: PresenceEventType.userReturned,
          timestamp: ts,
          stateLabel: PresenceStatus.present.name,
          metadata: {'faceCount': result.faceCount},
        );
      } else if (wasInitializing) {
        events = _appendEventIfNotDuplicate(
          events,
          sessionId: sessionId,
          type: PresenceEventType.userDetected,
          timestamp: ts,
          stateLabel: PresenceStatus.present.name,
          metadata: {'faceCount': result.faceCount},
        );
      }

      state = state.copyWith(
        status: PresenceStatus.present,
        lastDetectedAt: ts,
        clearAbsenceStartedAt: true,
        events: events,
        clearErrorMessage: true,
      );
      return;
    }

    // No face detected -> start or evaluate grace period
    final absenceStart = state.absenceStartedAt ?? ts;
    final absenceSeconds = ts.difference(absenceStart).inSeconds;
    if (absenceSeconds >= state.config.absenceGracePeriodSeconds) {
      final events = state.status != PresenceStatus.away
          ? _appendEventIfNotDuplicate(
              state.events,
              sessionId: sessionId,
              type: PresenceEventType.userAway,
              timestamp: ts,
              stateLabel: PresenceStatus.away.name,
              metadata: {'graceSeconds': state.config.absenceGracePeriodSeconds},
            )
          : state.events;
      state = state.copyWith(
        status: PresenceStatus.away,
        absenceStartedAt: absenceStart,
        events: events,
      );
    } else {
      state = state.copyWith(absenceStartedAt: absenceStart);
    }
  }

  /// Throttle-guarded and overlap-protected sample runner (also used in tests).
  Future<bool> runThrottledSample(
    DateTime timestamp,
    Future<PresenceDetectionResult> Function() sampleFn,
  ) async {
    if (!state.isActiveForVerification) return false;
    if (!shouldProcessSampleAt(timestamp)) return false;

    final gen = _generation;
    _isProcessingFrame = true;
    state = state.copyWith(lastSampleAt: timestamp);
    try {
      final res = await sampleFn();
      if (!mounted || gen != _generation) return false;
      processDetectionResult(res, generation: gen);
      return true;
    } catch (e) {
      if (!mounted || gen != _generation) return false;
      final events = _appendEventIfNotDuplicate(
        state.events,
        sessionId: state.sessionId ?? '',
        type: PresenceEventType.detectionError,
        timestamp: timestamp,
        stateLabel: PresenceStatus.error.name,
        metadata: {'reason': e.toString()},
      );
      state = state.copyWith(
        status: PresenceStatus.error,
        events: events,
        errorMessage: e.toString(),
      );
      return false;
    } finally {
      _isProcessingFrame = false;
    }
  }

  /// Throttle-guarded synthetic frame check helper for testing and stream wrappers.
  bool shouldProcessSampleAt(DateTime timestamp) {
    if (_isProcessingFrame) return false;
    if (state.lastSampleAt == null) return true;
    return timestamp.difference(state.lastSampleAt!).inMilliseconds >=
        state.config.samplingIntervalMs;
  }

  int get currentGeneration => _generation;

  Future<void> pauseDetection({DateTime? now}) async {
    if (state.status == PresenceStatus.stopped ||
        state.status == PresenceStatus.detectionPaused ||
        state.status == PresenceStatus.detectionUnavailable) {
      return;
    }
    _generation++;
    await _stopStreamIfAttached();
    final ts = now ?? DateTime.now();
    final events = _appendEventIfNotDuplicate(
      state.events,
      sessionId: state.sessionId ?? '',
      type: PresenceEventType.detectionPaused,
      timestamp: ts,
      stateLabel: PresenceStatus.detectionPaused.name,
    );
    state = state.copyWith(
      status: PresenceStatus.detectionPaused,
      isStreaming: false,
      clearAbsenceStartedAt: true,
      events: events,
    );
  }

  Future<void> resumeDetection({
    CameraController? cameraController,
    bool isSessionActive = true,
    DateTime? now,
  }) async {
    if (!state.isOptedIn || !isSessionActive) return;
    if (state.status != PresenceStatus.detectionPaused) return;
    if (!_repository.isSupportedOnPlatform) {
      state = state.copyWith(status: PresenceStatus.detectionUnavailable);
      return;
    }

    _generation++;
    final ts = now ?? DateTime.now();
    final events = _appendEventIfNotDuplicate(
      state.events,
      sessionId: state.sessionId ?? '',
      type: PresenceEventType.detectionResumed,
      timestamp: ts,
      stateLabel: PresenceStatus.initializing.name,
    );
    state = state.copyWith(
      status: PresenceStatus.initializing,
      clearAbsenceStartedAt: true,
      events: events,
      clearErrorMessage: true,
    );
    if (cameraController != null) {
      await attachCameraController(cameraController);
    }
  }

  Future<void> handleCameraStateChange(
    FocusCameraState cameraState, {
    bool isSessionActive = true,
    DateTime? now,
  }) async {
    if (!state.isOptedIn || state.status == PresenceStatus.stopped) return;
    final ts = now ?? DateTime.now();
    final sessionId = state.sessionId ?? '';

    switch (cameraState.status) {
      case FocusCameraStatus.pausedByLifecycle:
        await pauseDetection(now: ts);
        break;
      case FocusCameraStatus.permissionDenied:
      case FocusCameraStatus.permissionPermanentlyDenied:
        _generation++;
        await _stopStreamIfAttached();
        state = state.copyWith(
          status: PresenceStatus.permissionDenied,
          isStreaming: false,
          clearAbsenceStartedAt: true,
          errorMessage: cameraState.errorMessage ?? 'Camera permission denied.',
        );
        break;
      case FocusCameraStatus.unavailable:
        _generation++;
        await _stopStreamIfAttached();
        final events = _appendEventIfNotDuplicate(
          state.events,
          sessionId: sessionId,
          type: PresenceEventType.cameraUnavailable,
          timestamp: ts,
          stateLabel: PresenceStatus.cameraUnavailable.name,
        );
        state = state.copyWith(
          status: PresenceStatus.cameraUnavailable,
          isStreaming: false,
          clearAbsenceStartedAt: true,
          events: events,
          errorMessage: cameraState.errorMessage ?? 'Camera unavailable.',
        );
        break;
      case FocusCameraStatus.error:
        _generation++;
        await _stopStreamIfAttached();
        final events = _appendEventIfNotDuplicate(
          state.events,
          sessionId: sessionId,
          type: PresenceEventType.detectionError,
          timestamp: ts,
          stateLabel: PresenceStatus.error.name,
        );
        state = state.copyWith(
          status: PresenceStatus.error,
          isStreaming: false,
          clearAbsenceStartedAt: true,
          events: events,
          errorMessage: cameraState.errorMessage,
        );
        break;
      case FocusCameraStatus.disabled:
        await stopDetection(now: ts);
        break;
      case FocusCameraStatus.active:
        if (state.status == PresenceStatus.detectionPaused &&
            isSessionActive &&
            cameraState.controller != null) {
          await resumeDetection(
            cameraController: cameraState.controller,
            isSessionActive: isSessionActive,
            now: ts,
          );
        } else if (state.status == PresenceStatus.initializing &&
            !state.isStreaming &&
            cameraState.controller != null) {
          await attachCameraController(cameraState.controller!);
        }
        break;
      case FocusCameraStatus.requestingPermission:
      case FocusCameraStatus.initializing:
        break;
    }
  }

  Future<void> stopDetection({DateTime? now}) async {
    if (state.status == PresenceStatus.stopped) return;
    _generation++;
    await _stopStreamIfAttached();
    await _repository.dispose();

    final ts = now ?? DateTime.now();
    final events = state.sessionId != null
        ? _appendEventIfNotDuplicate(
            state.events,
            sessionId: state.sessionId!,
            type: PresenceEventType.detectionStopped,
            timestamp: ts,
            stateLabel: PresenceStatus.stopped.name,
          )
        : state.events;

    state = state.copyWith(
      status: PresenceStatus.stopped,
      isStreaming: false,
      clearAbsenceStartedAt: true,
      events: events,
    );
    unawaited(_persistSessionProgress(ts));
  }

  Future<void> pauseForTimer({DateTime? now}) async {
    if (!state.isOptedIn || state.sessionId == null) return;
    if (state.status == PresenceStatus.stopped) return;
    _generation++;
    await _stopStreamIfAttached();
    final ts = now ?? DateTime.now();
    final events = _appendEventIfNotDuplicate(
      state.events,
      sessionId: state.sessionId!,
      type: PresenceEventType.detectionPaused,
      timestamp: ts,
      stateLabel: 'timer_paused',
      metadata: const {'reason': 'timer_paused'},
    );
    state = state.copyWith(
      status: PresenceStatus.detectionPaused,
      isStreaming: false,
      clearAbsenceStartedAt: true,
      events: events,
    );
    await _persistSessionProgress(ts, isTimerPaused: true);
  }

  Future<void> resumeFromTimer({
    CameraController? cameraController,
    DateTime? now,
  }) async {
    if (!state.isOptedIn || state.sessionId == null) return;
    if (state.status == PresenceStatus.stopped) return;
    await resumeDetection(
      cameraController: cameraController,
      isSessionActive: true,
      now: now,
    );
    await _persistSessionProgress(now ?? DateTime.now(), isTimerPaused: false);
  }

  Future<PresenceSessionSummary?> finalizeSession({
    required String sessionId,
    required DateTime sessionStart,
    DateTime? sessionEnd,
    bool isCancelled = false,
  }) async {
    final endTs = sessionEnd ?? DateTime.now();
    await stopDetection(now: endTs);
    final summary = await _localStore.finalizeSession(
      sessionId: sessionId,
      sessionStart: _sessionStartedAt ?? sessionStart,
      sessionEnd: endTs,
      isCancelled: isCancelled,
    );
    _lastFinalizedSummary = summary;
    return summary;
  }

  Future<PresenceRecoveryResult> recoverForStudySession(
    StudySession? activeStudySession, {
    DateTime? now,
  }) async {
    final recovery = await _localStore.recoverInterruptedSession(
      activeStudySession: activeStudySession,
      now: now,
    );
    if (recovery.recoveredInterruptedSession && activeStudySession != null) {
      _sessionStartedAt = activeStudySession.startTime;
      state = PresenceControllerState(
        status: PresenceStatus.detectionPaused,
        sessionId: activeStudySession.id,
        isOptedIn: false, // Never auto-enable camera after restart without consent
        isStreaming: false,
        events: recovery.events,
        config: state.config,
      );
    }
    return recovery;
  }

  PresenceSessionSummary? computeCurrentSummary({DateTime? now}) {
    final sid = state.sessionId;
    final start = _sessionStartedAt;
    if (sid == null || start == null) return _lastFinalizedSummary;
    return _calculator.calculate(
      sessionId: sid,
      sessionStart: start,
      sessionEnd: now ?? DateTime.now(),
      events: state.events,
    );
  }

  Future<void> _persistSessionProgress(
    DateTime timestamp, {
    bool isTimerPaused = false,
  }) async {
    if (!mounted) return;
    final snapshot = state;
    final sid = snapshot.sessionId;
    if (sid == null) return;
    await _localStore.saveEventsForSession(sid, snapshot.events);
    if (snapshot.status != PresenceStatus.stopped) {
      await _localStore.saveRecoverableState(
        RecoverablePresenceState(
          sessionId: sid,
          sessionStartedAt: _sessionStartedAt ?? timestamp,
          lastHeartbeatAt: timestamp,
          lastKnownStatus: snapshot.status.name,
          isOptedIn: snapshot.isOptedIn,
          isTimerPaused: isTimerPaused,
        ),
      );
    }
  }

  Future<void> _stopStreamIfAttached() async {
    final controller = _attachedController;
    _attachedController = null;
    if (controller != null && controller.value.isStreamingImages) {
      try {
        await controller.stopImageStream();
      } catch (_) {
        // Ignore if camera was already disposed by lifecycle.
      }
    }
  }

  List<PresenceEvent> _appendEventIfNotDuplicate(
    List<PresenceEvent> current, {
    required String sessionId,
    required PresenceEventType type,
    required DateTime timestamp,
    required String stateLabel,
    Map<String, dynamic>? metadata,
  }) {
    if (current.isNotEmpty &&
        current.last.type == type &&
        current.last.stateLabel == stateLabel) {
      return current;
    }
    _eventCounter++;
    return [
      ...current,
      PresenceEvent(
        id: 'pe-$_eventCounter-${timestamp.microsecondsSinceEpoch}',
        sessionId: sessionId,
        type: type,
        timestamp: timestamp,
        stateLabel: stateLabel,
        metadata: metadata,
      ),
    ];
  }
}
