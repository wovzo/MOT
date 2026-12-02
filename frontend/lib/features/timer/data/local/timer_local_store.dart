import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/study_session_model.dart';

class PendingSyncOperation {
  final String clientSessionId;
  final Map<String, dynamic> payload;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;

  PendingSyncOperation({
    required this.clientSessionId,
    required this.payload,
    this.retryCount = 0,
    this.lastError,
    required this.createdAt,
  });

  PendingSyncOperation copyWith({
    int? retryCount,
    String? lastError,
    Map<String, dynamic>? payload,
  }) {
    return PendingSyncOperation(
      clientSessionId: clientSessionId,
      payload: payload ?? this.payload,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt,
    );
  }

  factory PendingSyncOperation.fromJson(Map<String, dynamic> json) {
    return PendingSyncOperation(
      clientSessionId: json['clientSessionId']?.toString() ?? '',
      payload: Map<String, dynamic>.from(json['payload'] as Map),
      retryCount: json['retryCount'] is int ? json['retryCount'] as int : 0,
      lastError: json['lastError']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt']).toLocal()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'clientSessionId': clientSessionId,
      'payload': payload,
      'retryCount': retryCount,
      'lastError': lastError,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }
}

class TimerBreakState {
  final bool isOnBreak;
  final DateTime? breakStartedAt;
  final int accumulatedBreakSeconds;
  final int breakDurationSeconds;

  const TimerBreakState({
    this.isOnBreak = false,
    this.breakStartedAt,
    this.accumulatedBreakSeconds = 0,
    this.breakDurationSeconds = 5 * 60,
  });

  int computeCurrentBreakElapsed({DateTime? now}) {
    if (!isOnBreak || breakStartedAt == null) return 0;
    final delta = (now ?? DateTime.now()).difference(breakStartedAt!).inSeconds;
    return delta > 0 ? delta : 0;
  }

  factory TimerBreakState.fromJson(Map<String, dynamic> json) {
    return TimerBreakState(
      isOnBreak: json['isOnBreak'] == true,
      breakStartedAt: json['breakStartedAt'] != null
          ? DateTime.parse(json['breakStartedAt']).toLocal()
          : null,
      accumulatedBreakSeconds: json['accumulatedBreakSeconds'] is int
          ? json['accumulatedBreakSeconds'] as int
          : 0,
      breakDurationSeconds: json['breakDurationSeconds'] is int
          ? json['breakDurationSeconds'] as int
          : 5 * 60,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'isOnBreak': isOnBreak,
      'breakStartedAt': breakStartedAt?.toUtc().toIso8601String(),
      'accumulatedBreakSeconds': accumulatedBreakSeconds,
      'breakDurationSeconds': breakDurationSeconds,
    };
  }
}

class TimerLocalStore {
  static const String _activeSessionKey = 'mot_timer_active_session_v1';
  static const String _cachedSessionsKey = 'mot_timer_cached_sessions_v1';
  static const String _pendingSyncKey = 'mot_timer_pending_sync_v1';
  static const String _breakStateKey = 'mot_timer_break_state_v1';

  final Map<String, String> _memoryFallback = {};

  Future<String?> _readString(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return _memoryFallback[key];
    }
  }

  Future<void> _writeString(String key, String? value) async {
    if (value == null) {
      _memoryFallback.remove(key);
    } else {
      _memoryFallback[key] = value;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
    } catch (_) {
      // Fallback already updated in memory for plugin-less test environments
    }
  }

  Future<StudySession?> getActiveSession() async {
    final raw = await _readString(_activeSessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return StudySession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveSession(StudySession? session) async {
    if (session == null) {
      await _writeString(_activeSessionKey, null);
    } else {
      await _writeString(_activeSessionKey, jsonEncode(session.toJson()));
    }
  }

  Future<List<StudySession>> getCachedSessions() async {
    final raw = await _readString(_cachedSessionsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => StudySession.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCachedSessions(List<StudySession> sessions) async {
    final encoded = jsonEncode(sessions.map((s) => s.toJson()).toList());
    await _writeString(_cachedSessionsKey, encoded);
  }

  Future<void> upsertCachedSession(StudySession session) async {
    final existing = await getCachedSessions();
    final idx = existing.indexWhere((s) =>
        s.id == session.id ||
        (session.clientSessionId != null &&
            s.clientSessionId == session.clientSessionId));
    if (idx >= 0) {
      existing[idx] = session;
    } else {
      existing.insert(0, session);
    }
    await saveCachedSessions(existing);
  }

  Future<List<PendingSyncOperation>> getPendingSyncOperations() async {
    final raw = await _readString(_pendingSyncKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PendingSyncOperation.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> savePendingSyncOperations(List<PendingSyncOperation> ops) async {
    if (ops.isEmpty) {
      await _writeString(_pendingSyncKey, null);
    } else {
      await _writeString(
          _pendingSyncKey, jsonEncode(ops.map((o) => o.toJson()).toList()));
    }
  }

  Future<void> enqueueSyncOperation(PendingSyncOperation op) async {
    final ops = await getPendingSyncOperations();
    final idx =
        ops.indexWhere((o) => o.clientSessionId == op.clientSessionId);
    if (idx >= 0) {
      ops[idx] = op;
    } else {
      ops.add(op);
    }
    await savePendingSyncOperations(ops);
  }

  Future<void> removeSyncOperation(String clientSessionId) async {
    final ops = await getPendingSyncOperations();
    ops.removeWhere((o) => o.clientSessionId == clientSessionId);
    await savePendingSyncOperations(ops);
  }

  Future<TimerBreakState> getBreakState() async {
    final raw = await _readString(_breakStateKey);
    if (raw == null || raw.isEmpty) return const TimerBreakState();
    try {
      return TimerBreakState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const TimerBreakState();
    }
  }

  Future<void> saveBreakState(TimerBreakState state) async {
    await _writeString(_breakStateKey, jsonEncode(state.toJson()));
  }

  Future<void> clearBreakState() async {
    await _writeString(_breakStateKey, null);
  }
}
