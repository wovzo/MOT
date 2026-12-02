class StudySession {
  final String id;
  final String title;
  final String? subjectId;
  final String? subjectName;
  final DateTime startTime;
  final DateTime? endTime;
  final int durationMinutes;
  final bool isCompleted;
  final bool isPaused;
  final DateTime? lastPausedAt;
  final DateTime? lastResumedAt;
  final int accumulatedSeconds;
  final int elapsedSeconds;
  final String studyMode;
  final int? targetDurationSeconds;
  final int? breakDurationSeconds;
  final int accumulatedBreakSeconds;
  final int pausedDurationSeconds;
  final bool isCancelled;
  final String? clientSessionId;
  final bool isSynced;
  final bool wasCameraEnabled;
  final int cameraEnabledSeconds;

  StudySession({
    required this.id,
    required this.title,
    this.subjectId,
    this.subjectName,
    required this.startTime,
    this.endTime,
    required this.durationMinutes,
    required this.isCompleted,
    this.isPaused = false,
    this.lastPausedAt,
    this.lastResumedAt,
    this.accumulatedSeconds = 0,
    this.elapsedSeconds = 0,
    this.studyMode = 'Normal',
    this.targetDurationSeconds,
    this.breakDurationSeconds,
    this.accumulatedBreakSeconds = 0,
    this.pausedDurationSeconds = 0,
    this.isCancelled = false,
    this.clientSessionId,
    this.isSynced = true,
    this.wasCameraEnabled = false,
    this.cameraEnabledSeconds = 0,
  });

  /// Computes accurate elapsed study seconds using timestamps rather than tick counters.
  int computeElapsedSeconds({DateTime? now}) {
    if (isCompleted || isCancelled) {
      return accumulatedSeconds > 0 ? accumulatedSeconds : durationMinutes * 60;
    }
    if (isPaused) {
      return accumulatedSeconds;
    }
    final anchor = lastResumedAt ?? startTime;
    final current = now ?? DateTime.now();
    final delta = current.difference(anchor).inSeconds;
    return accumulatedSeconds + (delta > 0 ? delta : 0);
  }

  StudySession copyWith({
    String? id,
    String? title,
    String? subjectId,
    String? subjectName,
    DateTime? startTime,
    DateTime? endTime,
    bool clearEndTime = false,
    int? durationMinutes,
    bool? isCompleted,
    bool? isPaused,
    DateTime? lastPausedAt,
    bool clearLastPausedAt = false,
    DateTime? lastResumedAt,
    bool clearLastResumedAt = false,
    int? accumulatedSeconds,
    int? elapsedSeconds,
    String? studyMode,
    int? targetDurationSeconds,
    int? breakDurationSeconds,
    int? accumulatedBreakSeconds,
    int? pausedDurationSeconds,
    bool? isCancelled,
    String? clientSessionId,
    bool? isSynced,
    bool? wasCameraEnabled,
    int? cameraEnabledSeconds,
  }) {
    return StudySession(
      id: id ?? this.id,
      title: title ?? this.title,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      startTime: startTime ?? this.startTime,
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
      durationMinutes: durationMinutes ?? this.durationMinutes,
      isCompleted: isCompleted ?? this.isCompleted,
      isPaused: isPaused ?? this.isPaused,
      lastPausedAt: clearLastPausedAt ? null : (lastPausedAt ?? this.lastPausedAt),
      lastResumedAt: clearLastResumedAt ? null : (lastResumedAt ?? this.lastResumedAt),
      accumulatedSeconds: accumulatedSeconds ?? this.accumulatedSeconds,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      studyMode: studyMode ?? this.studyMode,
      targetDurationSeconds: targetDurationSeconds ?? this.targetDurationSeconds,
      breakDurationSeconds: breakDurationSeconds ?? this.breakDurationSeconds,
      accumulatedBreakSeconds: accumulatedBreakSeconds ?? this.accumulatedBreakSeconds,
      pausedDurationSeconds: pausedDurationSeconds ?? this.pausedDurationSeconds,
      isCancelled: isCancelled ?? this.isCancelled,
      clientSessionId: clientSessionId ?? this.clientSessionId,
      isSynced: isSynced ?? this.isSynced,
      wasCameraEnabled: wasCameraEnabled ?? this.wasCameraEnabled,
      cameraEnabledSeconds: cameraEnabledSeconds ?? this.cameraEnabledSeconds,
    );
  }

  factory StudySession.fromJson(Map<String, dynamic> json) {
    final durationMins = json['durationMinutes'] is int ? json['durationMinutes'] as int : 0;
    final accumulated = json['accumulatedSeconds'] is int ? json['accumulatedSeconds'] as int : 0;
    final elapsed = json['elapsedSeconds'] is int
        ? json['elapsedSeconds'] as int
        : (accumulated > 0 ? accumulated : durationMins * 60);

    return StudySession(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subjectId: json['subjectId']?.toString(),
      subjectName: json['subjectName']?.toString(),
      startTime: DateTime.parse(json['startTime']).toLocal(),
      endTime: json['endTime'] != null ? DateTime.parse(json['endTime']).toLocal() : null,
      durationMinutes: durationMins,
      isCompleted: json['isCompleted'] == true,
      isPaused: json['isPaused'] == true,
      lastPausedAt: json['lastPausedAt'] != null ? DateTime.parse(json['lastPausedAt']).toLocal() : null,
      lastResumedAt: json['lastResumedAt'] != null ? DateTime.parse(json['lastResumedAt']).toLocal() : null,
      accumulatedSeconds: accumulated,
      elapsedSeconds: elapsed,
      studyMode: (json['studyMode']?.toString().isNotEmpty == true)
          ? json['studyMode'].toString()
          : 'Normal',
      targetDurationSeconds: json['targetDurationSeconds'] is int ? json['targetDurationSeconds'] as int : null,
      breakDurationSeconds: json['breakDurationSeconds'] is int ? json['breakDurationSeconds'] as int : null,
      accumulatedBreakSeconds: json['accumulatedBreakSeconds'] is int ? json['accumulatedBreakSeconds'] as int : 0,
      pausedDurationSeconds: json['pausedDurationSeconds'] is int ? json['pausedDurationSeconds'] as int : 0,
      isCancelled: json['isCancelled'] == true,
      clientSessionId: json['clientSessionId']?.toString(),
      isSynced: json['isSynced'] != false,
      wasCameraEnabled: json['wasCameraEnabled'] == true,
      cameraEnabledSeconds: json['cameraEnabledSeconds'] is int ? json['cameraEnabledSeconds'] as int : 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subjectId': subjectId,
      'subjectName': subjectName,
      'startTime': startTime.toUtc().toIso8601String(),
      'endTime': endTime?.toUtc().toIso8601String(),
      'durationMinutes': durationMinutes,
      'isCompleted': isCompleted,
      'isPaused': isPaused,
      'lastPausedAt': lastPausedAt?.toUtc().toIso8601String(),
      'lastResumedAt': lastResumedAt?.toUtc().toIso8601String(),
      'accumulatedSeconds': accumulatedSeconds,
      'elapsedSeconds': elapsedSeconds,
      'studyMode': studyMode,
      'targetDurationSeconds': targetDurationSeconds,
      'breakDurationSeconds': breakDurationSeconds,
      'accumulatedBreakSeconds': accumulatedBreakSeconds,
      'pausedDurationSeconds': pausedDurationSeconds,
      'isCancelled': isCancelled,
      'clientSessionId': clientSessionId,
      'isSynced': isSynced,
      'wasCameraEnabled': wasCameraEnabled,
      'cameraEnabledSeconds': cameraEnabledSeconds,
    };
  }
}

class SubjectStudyTotal {
  final String? subjectId;
  final String subjectName;
  final String colorHex;
  final int totalSeconds;
  final int totalMinutes;
  final int todaySeconds;
  final int todayMinutes;
  final int sessionCount;

  SubjectStudyTotal({
    this.subjectId,
    required this.subjectName,
    required this.colorHex,
    required this.totalSeconds,
    required this.totalMinutes,
    required this.todaySeconds,
    required this.todayMinutes,
    required this.sessionCount,
  });

  factory SubjectStudyTotal.fromJson(Map<String, dynamic> json) {
    return SubjectStudyTotal(
      subjectId: json['subjectId']?.toString(),
      subjectName: json['subjectName']?.toString() ?? 'General',
      colorHex: json['colorHex']?.toString() ?? '#6C5CE7',
      totalSeconds: json['totalSeconds'] is int ? json['totalSeconds'] as int : 0,
      totalMinutes: json['totalMinutes'] is int ? json['totalMinutes'] as int : 0,
      todaySeconds: json['todaySeconds'] is int ? json['todaySeconds'] as int : 0,
      todayMinutes: json['todayMinutes'] is int ? json['todayMinutes'] as int : 0,
      sessionCount: json['sessionCount'] is int ? json['sessionCount'] as int : 0,
    );
  }
}
