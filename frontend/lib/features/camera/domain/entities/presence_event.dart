enum PresenceEventType {
  detectionStarted,
  userDetected,
  userAway,
  userReturned,
  detectionPaused,
  detectionResumed,
  cameraUnavailable,
  detectionStopped,
  detectionError,
}

class PresenceEvent {
  final String id;
  final String sessionId;
  final PresenceEventType type;
  final DateTime timestamp;
  final String stateLabel;
  final Map<String, dynamic>? metadata;

  const PresenceEvent({
    required this.id,
    required this.sessionId,
    required this.type,
    required this.timestamp,
    required this.stateLabel,
    this.metadata,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sessionId': sessionId,
      'type': type.name,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'stateLabel': stateLabel,
      if (metadata != null) 'metadata': metadata,
    };
  }

  factory PresenceEvent.fromJson(Map<String, dynamic> json) {
    final typeName = json['type']?.toString() ?? 'detectionStarted';
    final type = PresenceEventType.values.firstWhere(
      (e) => e.name == typeName,
      orElse: () => PresenceEventType.detectionStarted,
    );
    return PresenceEvent(
      id: json['id']?.toString() ?? '',
      sessionId: json['sessionId']?.toString() ?? '',
      type: type,
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp'].toString()) ?? DateTime.now()
          : DateTime.now(),
      stateLabel: json['stateLabel']?.toString() ?? '',
      metadata: json['metadata'] is Map
          ? Map<String, dynamic>.from(json['metadata'] as Map)
          : null,
    );
  }
}
