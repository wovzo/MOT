import '../entities/presence_event.dart';
import '../entities/presence_session_summary.dart';

enum _IntervalBucket {
  present,
  away,
  unverified,
  paused,
}

/// Calculates non-overlapping, timestamp-based presence durations.
///
/// Rounding policy:
/// - Intervals are accumulated in milliseconds and converted to integer seconds
///   using largest-remainder allocation against the reconciled total active
///   milliseconds so `estimatedPresentSeconds + estimatedAwaySeconds +
///   unverifiedSeconds == totalActiveSeconds` with zero overlap or double-counting.
class PresenceDurationCalculator {
  PresenceSessionSummary calculate({
    required String sessionId,
    required DateTime sessionStart,
    required DateTime sessionEnd,
    required List<PresenceEvent> events,
    bool isFinalized = false,
    bool isCancelled = false,
  }) {
    final startUtc = sessionStart.toUtc();
    final rawEndUtc = sessionEnd.toUtc();
    final endUtc = rawEndUtc.isBefore(startUtc) ? startUtc : rawEndUtc;

    // Deduplicate by event ID and sort deterministically by timestamp.
    final seenIds = <String>{};
    final sorted = <PresenceEvent>[];
    for (final e in events) {
      if (e.id.isNotEmpty && !seenIds.add(e.id)) continue;
      sorted.add(e);
    }
    sorted.sort((a, b) => a.timestamp.toUtc().compareTo(b.timestamp.toUtc()));

    var presentMs = 0;
    var awayMs = 0;
    var unverifiedMs = 0;
    var pausedMs = 0;
    var awayCount = 0;
    var returnCount = 0;

    var currentBucket = _IntervalBucket.unverified;
    var cursor = startUtc;
    PresenceEvent? lastProcessed;

    void addSpan(DateTime from, DateTime to, _IntervalBucket bucket) {
      final delta = to.millisecondsSinceEpoch - from.millisecondsSinceEpoch;
      if (delta <= 0) return;
      switch (bucket) {
        case _IntervalBucket.present:
          presentMs += delta;
          break;
        case _IntervalBucket.away:
          awayMs += delta;
          break;
        case _IntervalBucket.unverified:
          unverifiedMs += delta;
          break;
        case _IntervalBucket.paused:
          pausedMs += delta;
          break;
      }
    }

    for (final event in sorted) {
      final rawTs = event.timestamp.toUtc();
      if (rawTs.isAfter(endUtc)) continue;
      final ts = rawTs.isBefore(cursor) ? cursor : rawTs;

      // Suppress consecutive duplicate events of the same type & stateLabel
      if (lastProcessed != null &&
          lastProcessed.type == event.type &&
          lastProcessed.stateLabel == event.stateLabel) {
        continue;
      }
      lastProcessed = event;

      addSpan(cursor, ts, currentBucket);
      cursor = ts;

      switch (event.type) {
        case PresenceEventType.userDetected:
          currentBucket = _IntervalBucket.present;
          break;
        case PresenceEventType.userAway:
          if (currentBucket != _IntervalBucket.away) {
            awayCount++;
          }
          currentBucket = _IntervalBucket.away;
          break;
        case PresenceEventType.userReturned:
          if (currentBucket == _IntervalBucket.away) {
            returnCount++;
          }
          currentBucket = _IntervalBucket.present;
          break;
        case PresenceEventType.detectionPaused:
          final isTimerPaused =
              event.metadata?['reason'] == 'timer_paused' ||
                  event.stateLabel == 'timer_paused';
          currentBucket = isTimerPaused
              ? _IntervalBucket.paused
              : _IntervalBucket.unverified;
          break;
        case PresenceEventType.detectionStarted:
        case PresenceEventType.detectionResumed:
        case PresenceEventType.cameraUnavailable:
        case PresenceEventType.detectionStopped:
        case PresenceEventType.detectionError:
          currentBucket = _IntervalBucket.unverified;
          break;
      }
    }

    addSpan(cursor, endUtc, currentBucket);

    final totalSpanMs =
        endUtc.millisecondsSinceEpoch - startUtc.millisecondsSinceEpoch;
    final pausedSecs = (pausedMs / 1000.0).floor();
    final totalSessionSecs = (totalSpanMs / 1000.0).floor();
    final targetActiveSecs =
        (totalSessionSecs - pausedSecs).clamp(0, totalSessionSecs);

    final allocated = _allocateSeconds(
      [presentMs, awayMs, unverifiedMs],
      targetActiveSecs,
    );

    final presentSecs = allocated[0];
    final awaySecs = allocated[1];
    final unverifiedSecs = allocated[2];
    final detectionAvailableSecs = presentSecs + awaySecs;

    final double? percentage = detectionAvailableSecs > 0
        ? ((presentSecs / detectionAvailableSecs) * 100.0).clamp(0.0, 100.0)
        : null;

    return PresenceSessionSummary(
      sessionId: sessionId,
      totalSessionSeconds: totalSessionSecs,
      estimatedPresentSeconds: presentSecs,
      estimatedAwaySeconds: awaySecs,
      unverifiedSeconds: unverifiedSecs,
      detectionAvailableSeconds: detectionAvailableSecs,
      pausedSeconds: pausedSecs,
      awayCount: awayCount,
      returnCount: returnCount,
      presencePercentage: percentage,
      isFinalized: isFinalized,
      isCancelled: isCancelled,
      sessionStartedAt: startUtc,
      finalizedAt: isFinalized ? endUtc : null,
    );
  }

  List<int> _allocateSeconds(List<int> bucketMs, int targetTotalSeconds) {
    final floors = bucketMs.map((ms) => ms ~/ 1000).toList();
    final remainders = bucketMs.map((ms) => ms % 1000).toList();
    var currentSum = floors.fold<int>(0, (a, b) => a + b);

    while (currentSum < targetTotalSeconds) {
      var bestIdx = -1;
      var bestRem = -1;
      for (var i = 0; i < remainders.length; i++) {
        if (bucketMs[i] > 0 && remainders[i] > bestRem) {
          bestRem = remainders[i];
          bestIdx = i;
        }
      }
      if (bestIdx < 0) {
        // Fallback: put remaining into unverified (index 2)
        floors[2]++;
      } else {
        floors[bestIdx]++;
        remainders[bestIdx] = -1;
      }
      currentSum++;
    }

    while (currentSum > targetTotalSeconds) {
      var bestIdx = -1;
      var smallestRem = 1001;
      for (var i = 0; i < floors.length; i++) {
        if (floors[i] > 0 && remainders[i] < smallestRem) {
          smallestRem = remainders[i];
          bestIdx = i;
        }
      }
      if (bestIdx < 0) break;
      floors[bestIdx]--;
      currentSum--;
    }

    return floors;
  }
}
