class PresenceSessionSummary {
  final String sessionId;
  final int totalSessionSeconds;
  final int estimatedPresentSeconds;
  final int estimatedAwaySeconds;
  final int unverifiedSeconds;
  final int detectionAvailableSeconds;
  final int pausedSeconds;
  final int awayCount;
  final int returnCount;
  final double? presencePercentage;
  final bool isFinalized;
  final bool isCancelled;
  final DateTime sessionStartedAt;
  final DateTime? finalizedAt;

  const PresenceSessionSummary({
    required this.sessionId,
    required this.totalSessionSeconds,
    required this.estimatedPresentSeconds,
    required this.estimatedAwaySeconds,
    required this.unverifiedSeconds,
    required this.detectionAvailableSeconds,
    this.pausedSeconds = 0,
    required this.awayCount,
    required this.returnCount,
    required this.presencePercentage,
    this.isFinalized = false,
    this.isCancelled = false,
    required this.sessionStartedAt,
    this.finalizedAt,
  });

  PresenceSessionSummary copyWith({
    bool? isFinalized,
    bool? isCancelled,
    DateTime? finalizedAt,
  }) {
    return PresenceSessionSummary(
      sessionId: sessionId,
      totalSessionSeconds: totalSessionSeconds,
      estimatedPresentSeconds: estimatedPresentSeconds,
      estimatedAwaySeconds: estimatedAwaySeconds,
      unverifiedSeconds: unverifiedSeconds,
      detectionAvailableSeconds: detectionAvailableSeconds,
      pausedSeconds: pausedSeconds,
      awayCount: awayCount,
      returnCount: returnCount,
      presencePercentage: presencePercentage,
      isFinalized: isFinalized ?? this.isFinalized,
      isCancelled: isCancelled ?? this.isCancelled,
      sessionStartedAt: sessionStartedAt,
      finalizedAt: finalizedAt ?? this.finalizedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'totalSessionSeconds': totalSessionSeconds,
      'estimatedPresentSeconds': estimatedPresentSeconds,
      'estimatedAwaySeconds': estimatedAwaySeconds,
      'unverifiedSeconds': unverifiedSeconds,
      'detectionAvailableSeconds': detectionAvailableSeconds,
      'pausedSeconds': pausedSeconds,
      'awayCount': awayCount,
      'returnCount': returnCount,
      'presencePercentage': presencePercentage,
      'isFinalized': isFinalized,
      'isCancelled': isCancelled,
      'sessionStartedAt': sessionStartedAt.toUtc().toIso8601String(),
      'finalizedAt': finalizedAt?.toUtc().toIso8601String(),
    };
  }

  factory PresenceSessionSummary.fromJson(Map<String, dynamic> json) {
    return PresenceSessionSummary(
      sessionId: json['sessionId']?.toString() ?? '',
      totalSessionSeconds: (json['totalSessionSeconds'] as num?)?.toInt() ?? 0,
      estimatedPresentSeconds:
          (json['estimatedPresentSeconds'] as num?)?.toInt() ?? 0,
      estimatedAwaySeconds:
          (json['estimatedAwaySeconds'] as num?)?.toInt() ?? 0,
      unverifiedSeconds: (json['unverifiedSeconds'] as num?)?.toInt() ?? 0,
      detectionAvailableSeconds:
          (json['detectionAvailableSeconds'] as num?)?.toInt() ?? 0,
      pausedSeconds: (json['pausedSeconds'] as num?)?.toInt() ?? 0,
      awayCount: (json['awayCount'] as num?)?.toInt() ?? 0,
      returnCount: (json['returnCount'] as num?)?.toInt() ?? 0,
      presencePercentage: (json['presencePercentage'] as num?)?.toDouble(),
      isFinalized: json['isFinalized'] as bool? ?? false,
      isCancelled: json['isCancelled'] as bool? ?? false,
      sessionStartedAt: json['sessionStartedAt'] != null
          ? DateTime.tryParse(json['sessionStartedAt'].toString()) ??
              DateTime.now().toUtc()
          : DateTime.now().toUtc(),
      finalizedAt: json['finalizedAt'] != null
          ? DateTime.tryParse(json['finalizedAt'].toString())
          : null,
    );
  }
}
