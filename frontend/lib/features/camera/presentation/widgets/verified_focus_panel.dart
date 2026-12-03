import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/camera_state.dart';
import '../../domain/entities/presence_session_summary.dart';
import '../../domain/entities/presence_state.dart';
import '../providers/camera_controller_provider.dart';
import '../providers/presence_detection_provider.dart';
import 'focus_summary_sheet.dart';
import 'presence_status_indicator.dart';
import 'privacy_explanation_dialog.dart';

class VerifiedFocusPanel extends ConsumerStatefulWidget {
  final String? activeSessionId;
  final DateTime? activeSessionStart;

  const VerifiedFocusPanel({
    super.key,
    this.activeSessionId,
    this.activeSessionStart,
  });

  @override
  ConsumerState<VerifiedFocusPanel> createState() => _VerifiedFocusPanelState();
}

class _VerifiedFocusPanelState extends ConsumerState<VerifiedFocusPanel> {
  bool _isExpanded = true;
  Timer? _counterTicker;

  @override
  void initState() {
    super.initState();
    _counterTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final pState = ref.read(presenceDetectionProvider);
      if (widget.activeSessionId != null &&
          (pState.isOptedIn || pState.events.isNotEmpty)) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _counterTicker?.cancel();
    super.dispose();
  }

  Future<void> _onEnablePressed() async {
    final presenceNotifier = ref.read(presenceDetectionProvider.notifier);
    final cameraNotifier = ref.read(focusCameraProvider.notifier);

    final storedConsent = await presenceNotifier.getStoredPrivacyConsent();
    if (!mounted) return;

    var consented = storedConsent == true;
    if (!consented) {
      final result = await PrivacyExplanationDialog.show(context);
      if (!mounted) return;
      if (result != true) {
        if (result == false) {
          await presenceNotifier.savePrivacyConsent(false);
          presenceNotifier.setOptedIn(false);
        }
        return;
      }
      await presenceNotifier.savePrivacyConsent(true);
      consented = true;
    }

    if (!mounted || !consented) return;
    presenceNotifier.setOptedIn(true);
    await cameraNotifier.enableCamera();
    if (!mounted) return;

    final camState = ref.read(focusCameraProvider);
    if (widget.activeSessionId != null) {
      await presenceNotifier.startDetection(
        sessionId: widget.activeSessionId!,
        cameraController: camState.controller,
        isOptedIn: true,
      );
      if (camState.status != FocusCameraStatus.active &&
          camState.status != FocusCameraStatus.initializing &&
          camState.status != FocusCameraStatus.requestingPermission) {
        await presenceNotifier.handleCameraStateChange(
          camState,
          isSessionActive: true,
        );
      }
    }
  }

  Future<void> _onDisablePressed() async {
    final presenceNotifier = ref.read(presenceDetectionProvider.notifier);
    final cameraNotifier = ref.read(focusCameraProvider.notifier);
    presenceNotifier.setOptedIn(false);
    await presenceNotifier.stopDetection();
    await cameraNotifier.disableCamera();
  }

  @override
  Widget build(BuildContext context) {
    final presenceState = ref.watch(presenceDetectionProvider);
    final cameraState = ref.watch(focusCameraProvider);
    final presenceNotifier = ref.read(presenceDetectionProvider.notifier);
    final cameraNotifier = ref.read(focusCameraProvider.notifier);

    final summary = presenceNotifier.computeCurrentSummary();
    final showPermissionSettings =
        presenceState.status == PresenceStatus.permissionDenied ||
            cameraState.status == FocusCameraStatus.permissionDenied ||
            cameraState.status == FocusCameraStatus.permissionPermanentlyDenied;

    return Container(
      key: const Key('verifiedFocusPanel'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: Color(0xFF00D9C0),
                size: 18,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Verified Focus',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                key: const Key('verifiedFocusPrivacyInfoButton'),
                onPressed: () => PrivacyExplanationDialog.show(
                  context,
                  isReviewMode: true,
                ),
                tooltip: 'Privacy & how estimation works',
                icon: const Icon(
                  Icons.info_outline,
                  color: Colors.white70,
                  size: 18,
                ),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                key: const Key('verifiedFocusExpandButton'),
                onPressed: () => setState(() => _isExpanded = !_isExpanded),
                tooltip: _isExpanded ? 'Collapse' : 'Expand',
                icon: Icon(
                  _isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: Colors.white70,
                  size: 20,
                ),
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
          if (_isExpanded) ...[
            const SizedBox(height: 8),
            if (!presenceState.isOptedIn &&
                presenceState.events.isEmpty &&
                widget.activeSessionId == null) ...[
              const Text(
                'Optional: Estimate how much of your session a face is visible in frame. The normal study timer works without camera access.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('enableVerifiedFocusButton'),
                  onPressed: _onEnablePressed,
                  icon: const Icon(
                    Icons.visibility_outlined,
                    color: Color(0xFF00D9C0),
                    size: 18,
                  ),
                  label: const Text(
                    'Enable Verified Focus',
                    style: TextStyle(
                      color: Color(0xFF00D9C0),
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF00D9C0)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ] else ...[
              PresenceStatusIndicator(
                status: presenceState.status,
                isOptedIn: presenceState.isOptedIn,
                detailMessage: _detailForState(presenceState, cameraState),
              ),
              if (summary != null) ...[
                const SizedBox(height: 10),
                _LiveCountersRow(summary: summary),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!presenceState.isOptedIn)
                    OutlinedButton.icon(
                      key: const Key('enableVerifiedFocusButton'),
                      onPressed: _onEnablePressed,
                      icon: const Icon(
                        Icons.visibility_outlined,
                        color: Color(0xFF00D9C0),
                        size: 17,
                      ),
                      label: const Text(
                        'Enable Verified Focus',
                        style: TextStyle(
                          color: Color(0xFF00D9C0),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF00D9C0)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    )
                  else
                    OutlinedButton.icon(
                      key: const Key('disableVerifiedFocusButton'),
                      onPressed: _onDisablePressed,
                      icon: const Icon(
                        Icons.visibility_off_outlined,
                        color: Colors.white70,
                        size: 17,
                      ),
                      label: const Text(
                        'Disable Detection',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  if (showPermissionSettings)
                    TextButton.icon(
                      key: const Key('verifiedFocusOpenSettingsButton'),
                      onPressed: cameraNotifier.openSettings,
                      icon: const Icon(
                        Icons.settings_outlined,
                        color: Colors.orangeAccent,
                        size: 17,
                      ),
                      label: const Text(
                        'Open Settings',
                        style: TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }

  String? _detailForState(
    PresenceControllerState presenceState,
    FocusCameraState cameraState,
  ) {
    if (!presenceState.isOptedIn &&
        presenceState.status == PresenceStatus.stopped) {
      return 'Optional camera estimation is off. Your timer runs normally.';
    }
    switch (presenceState.status) {
      case PresenceStatus.detectionUnavailable:
        return 'Presence detection is unavailable on this platform. Your study timer continues normally.';
      case PresenceStatus.permissionDenied:
        return 'Camera permission is required for presence estimation. Your study timer continues normally.';
      case PresenceStatus.cameraUnavailable:
        return 'Camera is unavailable. Your study timer continues normally.';
      case PresenceStatus.detectionPaused:
        return 'Detection paused. Intervals without detection are marked Unverified.';
      case PresenceStatus.error:
        return presenceState.errorMessage ??
            'Detection encountered an error. Your study timer continues normally.';
      case PresenceStatus.initializing:
      case PresenceStatus.present:
      case PresenceStatus.away:
      case PresenceStatus.stopped:
        return null;
    }
  }
}

class _LiveCountersRow extends StatelessWidget {
  final PresenceSessionSummary summary;

  const _LiveCountersRow({required this.summary});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _CounterPill(
          key: const Key('presentDurationCounter'),
          label: 'Present',
          value: formatPresenceDuration(summary.estimatedPresentSeconds),
          color: const Color(0xFF00D9C0),
        ),
        _CounterPill(
          key: const Key('awayDurationCounter'),
          label: 'Away',
          value: formatPresenceDuration(summary.estimatedAwaySeconds),
          color: Colors.amber,
        ),
        _CounterPill(
          key: const Key('unverifiedDurationCounter'),
          label: 'Unverified',
          value: formatPresenceDuration(summary.unverifiedSeconds),
          color: Colors.white70,
        ),
      ],
    );
  }
}

class _CounterPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _CounterPill({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF121026),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
