import 'package:flutter/material.dart';
import '../../domain/entities/presence_state.dart';

String presenceStatusLabel(PresenceStatus status) {
  switch (status) {
    case PresenceStatus.initializing:
      return 'Starting presence detection';
    case PresenceStatus.present:
      return 'Face detected';
    case PresenceStatus.away:
      return 'Face not detected';
    case PresenceStatus.detectionPaused:
      return 'Detection paused';
    case PresenceStatus.detectionUnavailable:
      return 'Presence detection unavailable';
    case PresenceStatus.permissionDenied:
      return 'Camera permission denied';
    case PresenceStatus.cameraUnavailable:
      return 'Camera unavailable';
    case PresenceStatus.error:
      return 'Detection error';
    case PresenceStatus.stopped:
      return 'Detection stopped';
  }
}

class PresenceStatusIndicator extends StatelessWidget {
  final PresenceStatus status;
  final bool isOptedIn;
  final String? detailMessage;

  const PresenceStatusIndicator({
    super.key,
    required this.status,
    this.isOptedIn = true,
    this.detailMessage,
  });

  @override
  Widget build(BuildContext context) {
    final visual = _visualForStatus(status);
    final label = presenceStatusLabel(status);

    return Semantics(
      label: 'Presence detection status: $label',
      child: Container(
        key: const Key('presenceStatusIndicator'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: visual.color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: visual.color.withValues(alpha: 0.45)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(visual.icon, color: visual.color, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: visual.color,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detailMessage != null && detailMessage!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detailMessage!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  _PresenceVisual _visualForStatus(PresenceStatus status) {
    switch (status) {
      case PresenceStatus.initializing:
        return const _PresenceVisual(
          icon: Icons.hourglass_top_rounded,
          color: Color(0xFF74B9FF),
        );
      case PresenceStatus.present:
        return const _PresenceVisual(
          icon: Icons.face_outlined,
          color: Color(0xFF00D9C0),
        );
      case PresenceStatus.away:
        return const _PresenceVisual(
          icon: Icons.person_off_outlined,
          color: Colors.amber,
        );
      case PresenceStatus.detectionPaused:
        return const _PresenceVisual(
          icon: Icons.pause_circle_outline,
          color: Colors.amberAccent,
        );
      case PresenceStatus.detectionUnavailable:
        return const _PresenceVisual(
          icon: Icons.desktop_access_disabled_outlined,
          color: Colors.white70,
        );
      case PresenceStatus.permissionDenied:
        return const _PresenceVisual(
          icon: Icons.no_photography_outlined,
          color: Colors.orangeAccent,
        );
      case PresenceStatus.cameraUnavailable:
        return const _PresenceVisual(
          icon: Icons.videocam_off_outlined,
          color: Colors.orangeAccent,
        );
      case PresenceStatus.error:
        return const _PresenceVisual(
          icon: Icons.error_outline,
          color: Colors.redAccent,
        );
      case PresenceStatus.stopped:
        return const _PresenceVisual(
          icon: Icons.stop_circle_outlined,
          color: Colors.white60,
        );
    }
  }
}

class _PresenceVisual {
  final IconData icon;
  final Color color;

  const _PresenceVisual({required this.icon, required this.color});
}
