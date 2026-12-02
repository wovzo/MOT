import 'dart:math';
import 'package:dio/dio.dart';
import '../../../../core/network_client.dart';
import '../local/timer_local_store.dart';
import '../models/study_session_model.dart';

class ActiveSessionConflictException implements Exception {
  final String message;
  ActiveSessionConflictException(this.message);
  @override
  String toString() => message;
}

class SyncFlushResult {
  final int syncedCount;
  final int remainingCount;
  final bool authExpired;
  final String? lastError;

  const SyncFlushResult({
    required this.syncedCount,
    required this.remainingCount,
    this.authExpired = false,
    this.lastError,
  });
}

class StudySessionRepository {
  final NetworkClient _networkClient;
  final TimerLocalStore _localStore;

  StudySessionRepository(this._networkClient, [TimerLocalStore? localStore])
      : _localStore = localStore ?? TimerLocalStore();

  TimerLocalStore get localStore => _localStore;

  String _generateClientSessionId() {
    final ts = DateTime.now().toUtc().microsecondsSinceEpoch;
    final rand = Random().nextInt(999999).toString().padLeft(6, '0');
    return 'mot-$ts-$rand';
  }

  bool _isConnectivityError(DioException e) {
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.response == null;
  }

  Future<int> getPendingSyncCount() async {
    final ops = await _localStore.getPendingSyncOperations();
    return ops.length;
  }

  Future<List<StudySession>> getStudySessions() async {
    await flushPendingSync();
    try {
      final response = await _networkClient.dio.get('studysessions');
      final List<dynamic> data = response.data;
      final remote = data.map((json) => StudySession.fromJson(json)).toList();

      // Merge any unsynced local sessions that are still pending
      final pendingOps = await _localStore.getPendingSyncOperations();
      final cached = await _localStore.getCachedSessions();
      final pendingIds = pendingOps.map((o) => o.clientSessionId).toSet();
      final unsyncedLocals = cached.where((c) =>
          !c.isSynced &&
          !c.isCancelled &&
          c.clientSessionId != null &&
          pendingIds.contains(c.clientSessionId) &&
          !remote.any((r) => r.clientSessionId == c.clientSessionId));

      final merged = [...unsyncedLocals, ...remote];
      await _localStore.saveCachedSessions(merged);
      return merged;
    } on DioException catch (e) {
      if (_isConnectivityError(e)) {
        return _localStore.getCachedSessions();
      }
      throw Exception(_extractErrorMessage(e, 'Failed to load study sessions'));
    }
  }

  Future<StudySession?> getActiveSession() async {
    final localActive = await _localStore.getActiveSession();

    try {
      final response = await _networkClient.dio.get('studysessions/active');
      if (response.statusCode == 204 ||
          response.data == null ||
          response.data == '') {
        // If we have an unsynced local active session (started offline), preserve it!
        if (localActive != null && !localActive.isSynced) {
          return localActive;
        }
        await _localStore.saveActiveSession(null);
        return null;
      }
      final remote = StudySession.fromJson(response.data);
      // Preserve local break accumulator if same session
      final merged = (localActive != null &&
              (localActive.id == remote.id ||
                  (localActive.clientSessionId != null &&
                      localActive.clientSessionId == remote.clientSessionId)))
          ? remote.copyWith(
              accumulatedBreakSeconds: max(
                remote.accumulatedBreakSeconds,
                localActive.accumulatedBreakSeconds,
              ),
            )
          : remote;
      await _localStore.saveActiveSession(merged);
      return merged;
    } on DioException catch (e) {
      if (e.response?.statusCode == 204) {
        if (localActive != null && !localActive.isSynced) {
          return localActive;
        }
        await _localStore.saveActiveSession(null);
        return null;
      }
      if (_isConnectivityError(e)) {
        return localActive;
      }
      throw Exception(
          _extractErrorMessage(e, 'Failed to retrieve active session'));
    }
  }

  Future<StudySession> startSession(
    String title, {
    String? subjectId,
    String studyMode = 'Normal',
    int? targetDurationSeconds,
    int? breakDurationSeconds,
  }) async {
    final existingLocal = await _localStore.getActiveSession();
    if (existingLocal != null &&
        !existingLocal.isCompleted &&
        !existingLocal.isCancelled) {
      throw ActiveSessionConflictException(
          'You already have an active study session.');
    }

    final clientSessionId = _generateClientSessionId();
    final now = DateTime.now();
    final payload = <String, dynamic>{
      'title': title,
      if (subjectId != null && subjectId.isNotEmpty) 'subjectId': subjectId,
      if (studyMode != 'Normal') 'studyMode': studyMode,
      if (studyMode != 'Normal') 'clientSessionId': clientSessionId,
      if (targetDurationSeconds != null)
        'targetDurationSeconds': targetDurationSeconds,
      if (breakDurationSeconds != null)
        'breakDurationSeconds': breakDurationSeconds,
    };

    try {
      final response = await _networkClient.dio.post(
        'studysessions/start',
        data: payload,
      );
      final session = StudySession.fromJson(response.data);
      await _localStore.saveActiveSession(session);
      return session;
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        throw ActiveSessionConflictException(
          _extractErrorMessage(
              e, 'You already have an active study session on another device.'),
        );
      }
      if (_isConnectivityError(e)) {
        final offlineSession = StudySession(
          id: clientSessionId,
          clientSessionId: clientSessionId,
          title: title,
          subjectId: (subjectId != null && subjectId.isNotEmpty)
              ? subjectId
              : null,
          startTime: now,
          lastResumedAt: now,
          durationMinutes: 0,
          isCompleted: false,
          isPaused: false,
          accumulatedSeconds: 0,
          elapsedSeconds: 0,
          studyMode: studyMode,
          targetDurationSeconds: targetDurationSeconds,
          breakDurationSeconds: breakDurationSeconds,
          isSynced: false,
        );
        await _localStore.saveActiveSession(offlineSession);
        return offlineSession;
      }
      throw Exception(
          _extractErrorMessage(e, 'Failed to start study session'));
    }
  }

  Future<StudySession> pauseSession(String sessionId) async {
    final now = DateTime.now();
    final local = await _localStore.getActiveSession();
    final localUpdated = local != null && !local.isPaused
        ? local.copyWith(
            isPaused: true,
            lastPausedAt: now,
            accumulatedSeconds: local.computeElapsedSeconds(now: now),
            elapsedSeconds: local.computeElapsedSeconds(now: now),
            clearLastResumedAt: true,
          )
        : local;

    if (local != null && !local.isSynced) {
      await _localStore.saveActiveSession(localUpdated);
      return localUpdated!;
    }

    try {
      final response =
          await _networkClient.dio.post('studysessions/$sessionId/pause');
      final session = StudySession.fromJson(response.data);
      await _localStore.saveActiveSession(session);
      return session;
    } on DioException catch (e) {
      if (_isConnectivityError(e) && localUpdated != null) {
        final offlinePaused = localUpdated.copyWith(isSynced: false);
        await _localStore.saveActiveSession(offlinePaused);
        return offlinePaused;
      }
      throw Exception(
          _extractErrorMessage(e, 'Failed to pause study session'));
    }
  }

  Future<StudySession> resumeSession(String sessionId) async {
    final now = DateTime.now();
    final local = await _localStore.getActiveSession();
    final addedPause = (local != null && local.isPaused && local.lastPausedAt != null)
        ? max(0, now.difference(local.lastPausedAt!).inSeconds)
        : 0;
    final localUpdated = local != null && local.isPaused
        ? local.copyWith(
            isPaused: false,
            lastResumedAt: now,
            clearLastPausedAt: true,
            pausedDurationSeconds: local.pausedDurationSeconds + addedPause,
          )
        : local;

    if (local != null && !local.isSynced) {
      await _localStore.saveActiveSession(localUpdated);
      return localUpdated!;
    }

    try {
      final response =
          await _networkClient.dio.post('studysessions/$sessionId/resume');
      final session = StudySession.fromJson(response.data);
      await _localStore.saveActiveSession(session);
      return session;
    } on DioException catch (e) {
      if (_isConnectivityError(e) && localUpdated != null) {
        final offlineResumed = localUpdated.copyWith(isSynced: false);
        await _localStore.saveActiveSession(offlineResumed);
        return offlineResumed;
      }
      throw Exception(
          _extractErrorMessage(e, 'Failed to resume study session'));
    }
  }

  Future<StudySession> endSession(
    String sessionId, {
    int? accumulatedBreakSeconds,
    bool? wasCameraEnabled,
    int? cameraEnabledSeconds,
  }) async {
    final now = DateTime.now();
    final local = await _localStore.getActiveSession();
    final finalSeconds = local != null
        ? local.computeElapsedSeconds(now: now)
        : 0;
    final breakSecs = accumulatedBreakSeconds ?? local?.accumulatedBreakSeconds ?? 0;
    final camEnabled = wasCameraEnabled ?? local?.wasCameraEnabled ?? false;
    final camSecs = cameraEnabledSeconds ?? local?.cameraEnabledSeconds ?? 0;

    if (local != null && !local.isSynced) {
      return _finalizeOfflineAndEnqueue(
        local,
        now: now,
        finalSeconds: finalSeconds,
        breakSecs: breakSecs,
        wasCameraEnabled: camEnabled,
        cameraEnabledSeconds: camSecs,
        isCancelled: false,
      );
    }

    try {
      final response = await _networkClient.dio.post(
        'studysessions/$sessionId/end',
        data: {
          'accumulatedBreakSeconds': breakSecs,
          'wasCameraEnabled': camEnabled,
          'cameraEnabledSeconds': camSecs,
        },
      );
      final session = StudySession.fromJson(response.data);
      await _localStore.saveActiveSession(null);
      await _localStore.clearBreakState();
      await _localStore.upsertCachedSession(session);
      return session;
    } on DioException catch (e) {
      if (_isConnectivityError(e) && local != null) {
        return _finalizeOfflineAndEnqueue(
          local,
          now: now,
          finalSeconds: finalSeconds,
          breakSecs: breakSecs,
          wasCameraEnabled: camEnabled,
          cameraEnabledSeconds: camSecs,
          isCancelled: false,
        );
      }
      throw Exception(_extractErrorMessage(e, 'Failed to end study session'));
    }
  }

  Future<StudySession> cancelSession(String sessionId) async {
    final now = DateTime.now();
    final local = await _localStore.getActiveSession();

    if (local != null && !local.isSynced) {
      return _finalizeOfflineAndEnqueue(
        local,
        now: now,
        finalSeconds: 0,
        breakSecs: 0,
        isCancelled: true,
      );
    }

    try {
      final response =
          await _networkClient.dio.post('studysessions/$sessionId/cancel');
      final session = StudySession.fromJson(response.data);
      await _localStore.saveActiveSession(null);
      await _localStore.clearBreakState();
      return session;
    } on DioException catch (e) {
      if (_isConnectivityError(e) && local != null) {
        return _finalizeOfflineAndEnqueue(
          local,
          now: now,
          finalSeconds: 0,
          breakSecs: 0,
          isCancelled: true,
        );
      }
      throw Exception(
          _extractErrorMessage(e, 'Failed to cancel study session'));
    }
  }

  Future<StudySession> _finalizeOfflineAndEnqueue(
    StudySession local, {
    required DateTime now,
    required int finalSeconds,
    required int breakSecs,
    bool wasCameraEnabled = false,
    int cameraEnabledSeconds = 0,
    required bool isCancelled,
  }) async {
    final clientId = local.clientSessionId ??
        (local.id.isNotEmpty ? local.id : _generateClientSessionId());
    final finalized = local.copyWith(
      clientSessionId: clientId,
      endTime: now,
      accumulatedSeconds: isCancelled ? 0 : finalSeconds,
      elapsedSeconds: isCancelled ? 0 : finalSeconds,
      accumulatedBreakSeconds: breakSecs,
      durationMinutes: isCancelled ? 0 : max(0, finalSeconds ~/ 60),
      isCompleted: !isCancelled,
      isCancelled: isCancelled,
      isPaused: false,
      isSynced: false,
      wasCameraEnabled: wasCameraEnabled,
      cameraEnabledSeconds: cameraEnabledSeconds,
    );

    final payload = {
      'clientSessionId': clientId,
      'title': finalized.title,
      if (finalized.subjectId != null) 'subjectId': finalized.subjectId,
      'studyMode': finalized.studyMode,
      if (finalized.targetDurationSeconds != null)
        'targetDurationSeconds': finalized.targetDurationSeconds,
      if (finalized.breakDurationSeconds != null)
        'breakDurationSeconds': finalized.breakDurationSeconds,
      'startTimeUtc': finalized.startTime.toUtc().toIso8601String(),
      'endTimeUtc': now.toUtc().toIso8601String(),
      'accumulatedSeconds': finalized.accumulatedSeconds,
      'accumulatedBreakSeconds': finalized.accumulatedBreakSeconds,
      'pausedDurationSeconds': finalized.pausedDurationSeconds,
      'isPaused': false,
      'isCompleted': !isCancelled,
      'isCancelled': isCancelled,
      'wasCameraEnabled': wasCameraEnabled,
      'cameraEnabledSeconds': cameraEnabledSeconds,
    };

    await _localStore.enqueueSyncOperation(PendingSyncOperation(
      clientSessionId: clientId,
      payload: payload,
      createdAt: now,
    ));
    await _localStore.saveActiveSession(null);
    await _localStore.clearBreakState();
    if (!isCancelled) {
      await _localStore.upsertCachedSession(finalized);
    }

    // Attempt immediate flush (safe no-op if still offline)
    await flushPendingSync();
    return finalized;
  }

  Future<SyncFlushResult> flushPendingSync() async {
    final ops = await _localStore.getPendingSyncOperations();
    if (ops.isEmpty) {
      return const SyncFlushResult(syncedCount: 0, remainingCount: 0);
    }

    int synced = 0;
    final remaining = <PendingSyncOperation>[];
    bool authExpired = false;
    String? lastError;

    for (var i = 0; i < ops.length; i++) {
      final op = ops[i];
      if (authExpired) {
        remaining.add(op);
        continue;
      }

      try {
        final response = await _networkClient.dio.post(
          'studysessions/sync',
          data: op.payload,
        );
        final syncedSession = StudySession.fromJson(response.data).copyWith(isSynced: true);
        if (!syncedSession.isCancelled) {
          await _localStore.upsertCachedSession(syncedSession);
        }
        synced++;
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == 401) {
          authExpired = true;
          lastError = 'Authentication expired. Please log in again to sync.';
          remaining.add(op.copyWith(
            retryCount: op.retryCount + 1,
            lastError: lastError,
          ));
        } else if (status == 409) {
          // Duplicate or conflict — drop only if already synced, otherwise keep
          lastError = _extractErrorMessage(e, 'Sync conflict');
          remaining.add(op.copyWith(
            retryCount: op.retryCount + 1,
            lastError: lastError,
          ));
        } else {
          lastError = _extractErrorMessage(e, 'Network unavailable');
          remaining.add(op.copyWith(
            retryCount: op.retryCount + 1,
            lastError: lastError,
          ));
        }
      } catch (e) {
        lastError = e.toString();
        remaining.add(op.copyWith(
          retryCount: op.retryCount + 1,
          lastError: lastError,
        ));
      }
    }

    await _localStore.savePendingSyncOperations(remaining);
    return SyncFlushResult(
      syncedCount: synced,
      remainingCount: remaining.length,
      authExpired: authExpired,
      lastError: lastError,
    );
  }

  Future<List<SubjectStudyTotal>> getSubjectTotals() async {
    try {
      final offsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
      final response = await _networkClient.dio.get(
        'studysessions/subject-totals',
        queryParameters: {'timeZoneOffsetMinutes': offsetMinutes},
      );
      final List<dynamic> data = response.data;
      return data.map((j) => SubjectStudyTotal.fromJson(j)).toList();
    } on DioException catch (e) {
      if (_isConnectivityError(e)) {
        return [];
      }
      throw Exception(
          _extractErrorMessage(e, 'Failed to load subject totals'));
    }
  }

  String _extractErrorMessage(DioException e, String defaultMessage) {
    final data = e.response?.data;
    if (data is Map) {
      final msg =
          data['error'] ?? data['Error'] ?? data['message'] ?? data['Message'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString().trim();
      }
    }
    return defaultMessage;
  }
}
