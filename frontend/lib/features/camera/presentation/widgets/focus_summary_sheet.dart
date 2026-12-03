import 'package:flutter/material.dart';
import '../../domain/entities/presence_session_summary.dart';

String formatPresenceDuration(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  final seconds = safe % 60;
  if (hours > 0) {
    return '${hours}h ${minutes}m ${seconds}s';
  }
  if (minutes > 0) {
    return '${minutes}m ${seconds}s';
  }
  return '${seconds}s';
}

class FocusSummarySheet extends StatelessWidget {
  final PresenceSessionSummary summary;
  final String? sessionTitle;

  const FocusSummarySheet({
    super.key,
    required this.summary,
    this.sessionTitle,
  });

  static Future<void> show(
    BuildContext context, {
    required PresenceSessionSummary summary,
    String? sessionTitle,
  }) {
    if (summary.isCancelled) return Future.value();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: FocusSummarySheet(
            summary: summary,
            sessionTitle: sessionTitle,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeStudySeconds =
        (summary.totalSessionSeconds - summary.pausedSeconds)
            .clamp(0, summary.totalSessionSeconds);
    final hasVerifiedTime =
        summary.detectionAvailableSeconds > 0 && summary.presencePercentage != null;
    final pctText = hasVerifiedTime
        ? '${summary.presencePercentage!.round()}%'
        : 'Presence data unavailable';

    return SafeArea(
      child: Container(
        key: const Key('focusSummarySheet'),
        margin: const EdgeInsets.fromLTRB(12, 24, 12, 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1B3A),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.analytics_outlined,
                    color: Color(0xFF00D9C0),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Verified Focus Summary',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (sessionTitle != null && sessionTitle!.isNotEmpty)
                          Text(
                            sessionTitle!,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('focusSummaryCloseIcon'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                    tooltip: 'Close summary',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF121026),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: hasVerifiedTime
                        ? const Color(0xFF00D9C0).withValues(alpha: 0.4)
                        : Colors.white12,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimated Presence',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      pctText,
                      key: const Key('focusSummaryPresencePercentage'),
                      style: TextStyle(
                        color: hasVerifiedTime
                            ? const Color(0xFF00D9C0)
                            : Colors.white,
                        fontSize: hasVerifiedTime ? 28 : 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hasVerifiedTime
                          ? summary.unverifiedSeconds > 0
                              ? 'Calculated over ${formatPresenceDuration(summary.detectionAvailableSeconds)} of verified camera time (${formatPresenceDuration(summary.unverifiedSeconds)} unverified excluded).'
                              : 'Calculated over ${formatPresenceDuration(summary.detectionAvailableSeconds)} of verified camera time.'
                          : 'Your study session was recorded normally without camera presence data.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              _SummaryMetricRow(
                label: 'Total study duration',
                value: formatPresenceDuration(activeStudySeconds),
                icon: Icons.timer_outlined,
                color: Colors.white,
              ),
              if (summary.pausedSeconds > 0)
                _SummaryMetricRow(
                  label: 'Timer paused',
                  value: formatPresenceDuration(summary.pausedSeconds),
                  icon: Icons.pause_circle_outline,
                  color: Colors.white60,
                ),
              _SummaryMetricRow(
                label: 'Estimated Present',
                value: formatPresenceDuration(summary.estimatedPresentSeconds),
                icon: Icons.face_outlined,
                color: const Color(0xFF00D9C0),
              ),
              _SummaryMetricRow(
                label: 'Estimated Away',
                value: formatPresenceDuration(summary.estimatedAwaySeconds),
                icon: Icons.person_off_outlined,
                color: Colors.amber,
              ),
              _SummaryMetricRow(
                label: 'Unverified',
                value: formatPresenceDuration(summary.unverifiedSeconds),
                icon: Icons.help_outline,
                color: Colors.white70,
              ),
              const Divider(color: Colors.white12, height: 20),
              Row(
                children: [
                  Expanded(
                    child: _CountChip(
                      label: 'Away count',
                      value: '${summary.awayCount}',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CountChip(
                      label: 'Return count',
                      value: '${summary.returnCount}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Colors.white60, size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Presence is estimated from face visibility in the camera frame. It does not measure attention, concentration, or actual studying.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('focusSummaryDoneButton'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6C5CE7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricRow extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryMetricRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final String value;

  const _CountChip({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF121026),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 11.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
