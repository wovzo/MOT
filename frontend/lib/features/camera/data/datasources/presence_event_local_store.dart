import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../domain/entities/presence_event.dart';
import '../../domain/entities/presence_session_summary.dart';
import '../../domain/services/presence_duration_calculator.dart';

class RecoverablePresenceState {
  final String sessionId;
  final DateTime sessionStartedAt;
  final DateTime lastHeartbeatAt;
  final String lastKnownStatus;
  final bool isOptedIn;
  final bool isTimerPaused;

  const RecoverablePresenceState({
    required this.sessionId,
    required this.sessionStartedAt,
    required this.lastHeartbeatAt,
    required this.lastKnownStatus,
    required this.isOptedIn,
    this.isTimerPaused = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'sessionStartedAt': sessionStartedAt.toUtc().toIso8601String(),
      'lastHeartbeatAt': lastHeartbeatAt.toUtc().toIso8601String(),
      'lastKnownStatus': lastKnownStatus,
      'isOptedIn': isOptedIn,
      'isTimerPaused': isTimerPaused,
    };
  }

  factory RecoverablePresenceState.fromJson(Map<String, dynamic> json) {
    return RecoverablePresenceState(
      sessionId: json['sessionId']?.toString() ?? '',
      sessionStartedAt: json['sessionStartedAt'] != null
          ? DateTime.tryParse(json['sessionStartedAt'].toString()) ??
              DateTime.now().toUtc()
          : DateTime.now().toUtc(),
      lastHeartbeatAt: json['lastHeartbeatAt'] != null
          ? DateTime.tryParse(json['lastHeartbeatAt'].toString()) ??
              DateTime.now().toUtc()
          : DateTime.now().toUtc(),
      lastKnownStatus: json['lastKnownStatus']?.toString() ?? 'stopped',
      isOptedIn: json['isOptedIn'] as bool? ?? false,
      isTimerPaused: json['isTimerPaused'] as bool? ?? false,
    );
  }
}

class PresenceRecoveryResult {
  final bool recoveredInterruptedSession;
  final bool finalizedOrphanSession;
  final String? recoveredSessionId;
  final List<PresenceEvent> events;

  const PresenceRecoveryResult({
    this.recoveredInterruptedSession = false,
    this.finalizedOrphanSession = false,
    this.recoveredSessionId,
    this.events = const [],
  });
}

class PresenceEventLocalStore {
  static const String _eventsPrefix = 'mot_presence_events_v1_';
  static const String _activeStateKey = 'mot_presence_active_state_v1';
  static const String _summariesKey = 'mot_presence_summaries_v1';
  static const String _privacyConsentKey = 'mot_presence_privacy_consent_v1';
  static const int currentPrivacyNoticeVersion = 1;
  static const int maxRetainedSummaries = 30;

  final Map<String, String> _memoryFallback = {};
  final PresenceDurationCalculator _calculator;

  PresenceEventLocalStore({PresenceDurationCalculator? calculator})
      : _calculator = calculator ?? PresenceDurationCalculator();

  Future<SharedPreferences?> _getPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readString(String key) async {
    final prefs = await _getPrefs();
    if (prefs != null) return prefs.getString(key);
    return _memoryFallback[key];
  }

  Future<void> _writeString(String key, String? value) async {
    final prefs = await _getPrefs();
    if (prefs != null) {
      if (value == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
      return;
    }
    if (value == null) {
      _memoryFallback.remove(key);
    } else {
      _memoryFallback[key] = value;
    }
  }

  Future<List<PresenceEvent>> getEventsForSession(String sessionId) async {
    final raw = await _readString('$_eventsPrefix$sessionId');
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PresenceEvent.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> appendEvent(PresenceEvent event) async {
    final existingSummary = await getSummary(event.sessionId);
    if (existingSummary != null && existingSummary.isFinalized) {
      // Finalized sessions are immutable; late events are rejected.
      return false;
    }

    final events = List<PresenceEvent>.from(
        await getEventsForSession(event.sessionId));
    if (events.any((e) => e.id == event.id)) {
      return false;
    }
    if (events.isNotEmpty &&
        events.last.type == event.type &&
        events.last.stateLabel == event.stateLabel) {
      return false;
    }
    events.add(event);
    await _writeString(
      '$_eventsPrefix${event.sessionId}',
      jsonEncode(events.map((e) => e.toJson()).toList()),
    );
    return true;
  }

  Future<void> saveEventsForSession(
    String sessionId,
    List<PresenceEvent> events,
  ) async {
    final existingSummary = await getSummary(sessionId);
    if (existingSummary != null && existingSummary.isFinalized) {
      return;
    }
    final deduped = <PresenceEvent>[];
    final seenIds = <String>{};
    for (final e in events) {
      if (e.id.isNotEmpty && !seenIds.add(e.id)) continue;
      if (deduped.isNotEmpty &&
          deduped.last.type == e.type &&
          deduped.last.stateLabel == e.stateLabel) {
        continue;
      }
      deduped.add(e);
    }
    await _writeString(
      '$_eventsPrefix$sessionId',
      jsonEncode(deduped.map((e) => e.toJson()).toList()),
    );
  }

  Future<RecoverablePresenceState?> getRecoverableState() async {
    final raw = await _readString(_activeStateKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return RecoverablePresenceState.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveRecoverableState(RecoverablePresenceState? state) async {
    if (state == null) {
      await _writeString(_activeStateKey, null);
      return;
    }
    await _writeString(_activeStateKey, jsonEncode(state.toJson()));
  }

  Future<PresenceSessionSummary?> getSummary(String sessionId) async {
    final all = await getAllSummaries();
    for (final s in all) {
      if (s.sessionId == sessionId) return s;
    }
    return null;
  }

  Future<List<PresenceSessionSummary>> getAllSummaries() async {
    final raw = await _readString(_summariesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PresenceSessionSummary.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<PresenceSessionSummary> finalizeSession({
    required String sessionId,
    required DateTime sessionStart,
    required DateTime sessionEnd,
    bool isCancelled = false,
  }) async {
    final existing = await getSummary(sessionId);
    if (existing != null && existing.isFinalized) {
      return existing;
    }

    final events = await getEventsForSession(sessionId);
    final summary = _calculator.calculate(
      sessionId: sessionId,
      sessionStart: sessionStart,
      sessionEnd: sessionEnd,
      events: events,
      isFinalized: true,
      isCancelled: isCancelled,
    );

    final summaries = List<PresenceSessionSummary>.from(await getAllSummaries());
    summaries.removeWhere((s) => s.sessionId == sessionId);
    summaries.insert(0, summary);

    // Retention policy: keep up to maxRetainedSummaries; prune older events.
    if (summaries.length > maxRetainedSummaries) {
      final pruned = summaries.sublist(maxRetainedSummaries);
      summaries.removeRange(maxRetainedSummaries, summaries.length);
      for (final old in pruned) {
        await clearSessionEvents(old.sessionId);
      }
    }

    await _writeString(
      _summariesKey,
      jsonEncode(summaries.map((s) => s.toJson()).toList()),
    );
    await saveRecoverableState(null);
    return summary;
  }

  Future<void> clearSessionEvents(String sessionId) async {
    await _writeString('$_eventsPrefix$sessionId', null);
  }

  /// Recovers presence tracking state after app restart or termination.
  /// Any gap while the app was terminated is classified strictly as Unverified.
  Future<PresenceRecoveryResult> recoverInterruptedSession({
    required StudySession? activeStudySession,
    DateTime? now,
  }) async {
    final recoverable = await getRecoverableState();
    if (recoverable == null) {
      return const PresenceRecoveryResult();
    }

    if (activeStudySession == null ||
        activeStudySession.id != recoverable.sessionId ||
        activeStudySession.isCompleted ||
        activeStudySession.isCancelled) {
      await finalizeSession(
        sessionId: recoverable.sessionId,
        sessionStart: recoverable.sessionStartedAt,
        sessionEnd: recoverable.lastHeartbeatAt,
        isCancelled: activeStudySession?.isCancelled ?? false,
      );
      return PresenceRecoveryResult(
        finalizedOrphanSession: true,
        recoveredSessionId: recoverable.sessionId,
      );
    }

    // Active session still running -> classify termination gap as Unverified.
    final gapEvent = PresenceEvent(
      id: 'pe-recovery-${recoverable.lastHeartbeatAt.microsecondsSinceEpoch}',
      sessionId: recoverable.sessionId,
      type: PresenceEventType.detectionPaused,
      timestamp: recoverable.lastHeartbeatAt,
      stateLabel: 'app_terminated_gap',
      metadata: const {'reason': 'app_terminated_gap'},
    );
    await appendEvent(gapEvent);

    final updatedEvents = await getEventsForSession(recoverable.sessionId);
    await saveRecoverableState(
      RecoverablePresenceState(
        sessionId: recoverable.sessionId,
        sessionStartedAt: recoverable.sessionStartedAt,
        lastHeartbeatAt: (now ?? DateTime.now()).toUtc(),
        lastKnownStatus: 'detectionPaused',
        isOptedIn: recoverable.isOptedIn,
        isTimerPaused: activeStudySession.isPaused,
      ),
    );

    return PresenceRecoveryResult(
      recoveredInterruptedSession: true,
      recoveredSessionId: recoverable.sessionId,
      events: updatedEvents,
    );
  }

  /// Returns `true` if the user consented to the current privacy notice version,
  /// `false` if they explicitly declined, or `null` if no valid consent exists.
  Future<bool?> getPrivacyConsent() async {
    final raw = await _readString(_privacyConsentKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final version = (decoded['version'] as num?)?.toInt() ?? 0;
      if (version != currentPrivacyNoticeVersion) return null;
      return decoded['optedIn'] as bool?;
    } catch (_) {
      return null;
    }
  }

  Future<void> savePrivacyConsent(bool optedIn) async {
    await _writeString(
      _privacyConsentKey,
      jsonEncode({
        'version': currentPrivacyNoticeVersion,
        'optedIn': optedIn,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }

  Future<void> clearPrivacyConsent() async {
    await _writeString(_privacyConsentKey, null);
  }
}
