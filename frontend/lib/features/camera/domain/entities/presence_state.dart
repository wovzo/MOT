import 'presence_event.dart';

enum PresenceStatus {
  initializing,
  present,
  away,
  detectionPaused,
  detectionUnavailable,
  permissionDenied,
  cameraUnavailable,
  error,
  stopped,
}

class PresenceConfig {
  final int samplingIntervalMs;
  final int absenceGracePeriodSeconds;

  const PresenceConfig({
    this.samplingIntervalMs = 1500,
    this.absenceGracePeriodSeconds = 10,
  });
}

class PresenceDetectionResult {
  final bool faceDetected;
  final int faceCount;
  final DateTime timestamp;
  final String? errorMessage;

  const PresenceDetectionResult({
    required this.faceDetected,
    required this.faceCount,
    required this.timestamp,
    this.errorMessage,
  });
}

class PresenceControllerState {
  final PresenceStatus status;
  final String? sessionId;
  final bool isOptedIn;
  final bool isStreaming;
  final DateTime? lastSampleAt;
  final DateTime? lastDetectedAt;
  final DateTime? absenceStartedAt;
  final List<PresenceEvent> events;
  final String? errorMessage;
  final PresenceConfig config;

  const PresenceControllerState({
    this.status = PresenceStatus.stopped,
    this.sessionId,
    this.isOptedIn = false,
    this.isStreaming = false,
    this.lastSampleAt,
    this.lastDetectedAt,
    this.absenceStartedAt,
    this.events = const [],
    this.errorMessage,
    this.config = const PresenceConfig(),
  });

  bool get isActiveForVerification =>
      status == PresenceStatus.initializing ||
      status == PresenceStatus.present ||
      status == PresenceStatus.away;

  PresenceControllerState copyWith({
    PresenceStatus? status,
    String? sessionId,
    bool clearSessionId = false,
    bool? isOptedIn,
    bool? isStreaming,
    DateTime? lastSampleAt,
    bool clearLastSampleAt = false,
    DateTime? lastDetectedAt,
    bool clearLastDetectedAt = false,
    DateTime? absenceStartedAt,
    bool clearAbsenceStartedAt = false,
    List<PresenceEvent>? events,
    String? errorMessage,
    bool clearErrorMessage = false,
    PresenceConfig? config,
  }) {
    return PresenceControllerState(
      status: status ?? this.status,
      sessionId: clearSessionId ? null : (sessionId ?? this.sessionId),
      isOptedIn: isOptedIn ?? this.isOptedIn,
      isStreaming: isStreaming ?? this.isStreaming,
      lastSampleAt:
          clearLastSampleAt ? null : (lastSampleAt ?? this.lastSampleAt),
      lastDetectedAt:
          clearLastDetectedAt ? null : (lastDetectedAt ?? this.lastDetectedAt),
      absenceStartedAt: clearAbsenceStartedAt
          ? null
          : (absenceStartedAt ?? this.absenceStartedAt),
      events: events ?? this.events,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      config: config ?? this.config,
    );
  }
}
