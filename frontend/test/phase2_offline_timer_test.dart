import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/features/timer/data/local/timer_local_store.dart';
import 'package:mind_on_track/features/timer/data/models/study_session_model.dart';
import 'package:mind_on_track/features/timer/data/repositories/study_session_repository.dart';

class _TestNetworkClient extends NetworkClient {
  final Future<Response> Function(RequestOptions options) onRequest;
  _TestNetworkClient(this.onRequest);

  @override
  Dio get dio {
    final d = Dio();
    d.httpClientAdapter = _TestAdapter(onRequest);
    return d;
  }
}

class _TestAdapter implements HttpClientAdapter {
  final Future<Response> Function(RequestOptions options) handler;
  _TestAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    try {
      final response = await handler(options);
      return ResponseBody.fromString(
        response.data is String ? response.data : jsonEncode(response.data),
        response.statusCode ?? 200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    } on DioException catch (e) {
      if (e.response != null) {
        return ResponseBody.fromString(
          e.response!.data is String
              ? e.response!.data
              : jsonEncode(e.response!.data),
          e.response!.statusCode ?? 400,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      rethrow;
    }
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 2 Offline Timer & Sync Tests', () {
    test('computeElapsedSeconds calculates accurately from timestamps', () {
      final start = DateTime(2026, 12, 2, 10, 0, 0);
      final resumed = DateTime(2026, 12, 2, 10, 10, 0);
      final running = StudySession(
        id: 's1',
        title: 'Math',
        startTime: start,
        lastResumedAt: resumed,
        accumulatedSeconds: 300,
        durationMinutes: 5,
        isCompleted: false,
        isPaused: false,
      );

      final now = DateTime(2026, 12, 2, 10, 12, 30);
      expect(running.computeElapsedSeconds(now: now), 450);

      final paused = running.copyWith(isPaused: true, accumulatedSeconds: 450);
      expect(
        paused.computeElapsedSeconds(now: DateTime(2026, 12, 2, 10, 20, 0)),
        450,
      );
    });

    test('offline start, pause, resume, end persists locally and queues sync',
        () async {
      bool isOnline = false;
      int syncCalls = 0;

      final client = _TestNetworkClient((options) async {
        if (!isOnline) {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
            message: 'No internet',
          );
        }
        if (options.path.endsWith('studysessions/sync')) {
          syncCalls++;
          final body = options.data as Map<String, dynamic>;
          return Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'id': 'server-123',
              'clientSessionId': body['clientSessionId'],
              'title': body['title'],
              'studyMode': body['studyMode'],
              'startTime': body['startTimeUtc'],
              'endTime': body['endTimeUtc'],
              'durationMinutes': 10,
              'accumulatedSeconds': body['accumulatedSeconds'],
              'isCompleted': true,
              'isPaused': false,
              'isCancelled': false,
            },
          );
        }
        return Response(requestOptions: options, statusCode: 200, data: []);
      });

      final store = TimerLocalStore();
      final repo = StudySessionRepository(client, store);

      // 1. Start offline
      final started = await repo.startSession(
        'Offline Physics',
        studyMode: 'DeepFocus',
      );
      expect(started.isSynced, isFalse);
      expect(started.studyMode, 'DeepFocus');

      // 2. Restart recovery from local store
      final recovered = await repo.getActiveSession();
      expect(recovered, isNotNull);
      expect(recovered!.clientSessionId, started.clientSessionId);

      // 3. Pause & Resume offline
      final paused = await repo.pauseSession(started.id);
      expect(paused.isPaused, isTrue);
      final resumed = await repo.resumeSession(started.id);
      expect(resumed.isPaused, isFalse);

      // 4. End offline -> enqueued in pending sync
      final ended = await repo.endSession(started.id);
      expect(ended.isCompleted, isTrue);
      expect(await repo.getPendingSyncCount(), 1);
      expect(await repo.getActiveSession(), isNull);

      // 5. Reconnect & flush
      isOnline = true;
      final flushRes = await repo.flushPendingSync();
      expect(flushRes.syncedCount, 1);
      expect(flushRes.remainingCount, 0);
      expect(syncCalls, 1);
      expect(await repo.getPendingSyncCount(), 0);
    });

    test('expired authentication (401) preserves pending local sessions',
        () async {
      final client = _TestNetworkClient((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 401,
            data: {'error': 'Unauthorized'},
          ),
        );
      });

      final store = TimerLocalStore();
      await store.enqueueSyncOperation(PendingSyncOperation(
        clientSessionId: 'mot-401-test',
        payload: {'clientSessionId': 'mot-401-test', 'title': 'Keep Me'},
        createdAt: DateTime.now(),
      ));

      final repo = StudySessionRepository(client, store);
      final res = await repo.flushPendingSync();

      expect(res.authExpired, isTrue);
      expect(res.remainingCount, 1);
      expect(await repo.getPendingSyncCount(), 1);
    });

    test('multi-device 409 conflict throws ActiveSessionConflictException',
        () async {
      final client = _TestNetworkClient((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: options,
            statusCode: 409,
            data: {'error': 'You already have an active study session.'},
          ),
        );
      });

      final repo = StudySessionRepository(client, TimerLocalStore());
      expect(
        () => repo.startSession('Second Device'),
        throwsA(isA<ActiveSessionConflictException>()),
      );
    });

    test('offline cancel marks cancelled and clears active session', () async {
      final client = _TestNetworkClient((options) async {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });

      final store = TimerLocalStore();
      final repo = StudySessionRepository(client, store);

      final started = await repo.startSession('Accidental');
      final cancelled = await repo.cancelSession(started.id);

      expect(cancelled.isCancelled, isTrue);
      expect(cancelled.isCompleted, isFalse);
      expect(await repo.getActiveSession(), isNull);
      expect(await repo.getPendingSyncCount(), 1);
    });

    test('Pomodoro break state persists and calculates elapsed break', () async {
      final store = TimerLocalStore();
      final breakStart = DateTime.now().subtract(const Duration(seconds: 90));
      final state = TimerBreakState(
        isOnBreak: true,
        breakStartedAt: breakStart,
        accumulatedBreakSeconds: 120,
        breakDurationSeconds: 300,
      );

      await store.saveBreakState(state);
      final loaded = await store.getBreakState();
      expect(loaded.isOnBreak, isTrue);
      expect(loaded.accumulatedBreakSeconds, 120);
      expect(loaded.computeCurrentBreakElapsed(), greaterThanOrEqualTo(89));
    });
  });
}
