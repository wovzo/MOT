import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../domain/entities/focus_restriction_state.dart';
import '../providers/focus_mode_providers.dart';

class ActiveFocusSessionScreen extends ConsumerStatefulWidget {
  const ActiveFocusSessionScreen({super.key});

  @override
  ConsumerState<ActiveFocusSessionScreen> createState() =>
      _ActiveFocusSessionScreenState();
}

class _ActiveFocusSessionScreenState
    extends ConsumerState<ActiveFocusSessionScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref
          .read(focusSessionControllerProvider.notifier)
          .recalculateFromTimestamps();
    }
  }

  String _formatDuration(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final h = safe ~/ 3600;
    final m = (safe % 3600) ~/ 60;
    final s = safe % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(focusSessionControllerProvider);
    final controller = ref.read(focusSessionControllerProvider.notifier);
    final session = state.activeSession;
    final restriction = state.activeRestriction;

    if (session == null || !state.hasActiveSession) {
      return Scaffold(
        backgroundColor: AppTheme.midnightBase,
        appBar: AppBar(
          title: const Text('Focus Session'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle_outline,
                    color: AppTheme.growthTeal, size: 56),
                const SizedBox(height: 12),
                const Text(
                  'No active focus session.',
                  style: TextStyle(color: Colors.white, fontSize: 18),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to Focus Mode'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final targetSeconds = session.targetDurationSeconds ??
        ((restriction?.targetDurationMinutes ?? 45) * 60);
    final elapsed = state.elapsedSeconds;
    final remaining = targetSeconds - elapsed;
    final progress = targetSeconds > 0
        ? (elapsed / targetSeconds).clamp(0.0, 1.0)
        : 0.0;

    final isWide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: Text(restriction?.profileName ?? session.title),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (restriction != null &&
              restriction.enforcementStatus ==
                  RestrictionEnforcementStatus.active)
            TextButton.icon(
              onPressed: () => controller.emergencyReleaseRestrictions(),
              icon: const Icon(Icons.emergency_outlined,
                  color: AppTheme.streakAmber, size: 18),
              label: const Text(
                'Emergency Exit',
                style: TextStyle(color: AppTheme.streakAmber),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: isWide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 3,
                        child: _buildTimerPanel(
                          context,
                          state,
                          controller,
                          elapsed,
                          remaining,
                          progress,
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 2,
                        child: _buildRestrictionDetailsPanel(state),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      _buildTimerPanel(
                        context,
                        state,
                        controller,
                        elapsed,
                        remaining,
                        progress,
                      ),
                      const SizedBox(height: 20),
                      _buildRestrictionDetailsPanel(state),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimerPanel(
    BuildContext context,
    FocusSessionState state,
    FocusSessionController controller,
    int elapsed,
    int remaining,
    double progress,
  ) {
    final session = state.activeSession!;
    final restriction = state.activeRestriction;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              Chip(
                label: Text(
                  session.isPaused ? 'Timer Paused' : 'Timer Running',
                ),
                backgroundColor: (session.isPaused
                        ? AppTheme.streakAmber
                        : AppTheme.growthTeal)
                    .withValues(alpha: 0.2),
                labelStyle: TextStyle(
                  color: session.isPaused
                      ? AppTheme.streakAmber
                      : AppTheme.growthTeal,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Chip(
                label: Text(session.studyMode),
                backgroundColor: AppTheme.focusPurple.withValues(alpha: 0.25),
                labelStyle: const TextStyle(color: Colors.white),
              ),
              if (restriction?.strictMode == true)
                Chip(
                  avatar: const Icon(Icons.lock_outline,
                      size: 16, color: AppTheme.streakAmber),
                  label: const Text('Strict Mode'),
                  backgroundColor:
                      AppTheme.streakAmber.withValues(alpha: 0.2),
                  labelStyle: const TextStyle(color: AppTheme.streakAmber),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: 200,
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 10,
                  backgroundColor: Colors.white10,
                  color: session.isPaused
                      ? AppTheme.streakAmber
                      : AppTheme.growthTeal,
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        remaining > 0
                            ? _formatDuration(remaining)
                            : _formatDuration(elapsed),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        remaining > 0 ? 'Remaining' : 'Elapsed',
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Elapsed: ${_formatDuration(elapsed)}',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          if (state.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              state.errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.alertRed, fontSize: 13),
            ),
          ],
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: state.isActionBusy
                    ? null
                    : () {
                        if (session.isPaused) {
                          controller.resumeFocusSession();
                        } else {
                          controller.pauseFocusSession();
                        }
                      },
                icon: Icon(
                  session.isPaused ? Icons.play_arrow : Icons.pause,
                ),
                label: Text(session.isPaused ? 'Resume' : 'Pause'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.focusPurple,
                  foregroundColor: Colors.white,
                ),
              ),
              ElevatedButton.icon(
                onPressed: state.isActionBusy
                    ? null
                    : () async {
                        final ok = await controller.endFocusSession();
                        if (ok && context.mounted) Navigator.pop(context);
                      },
                icon: const Icon(Icons.stop_circle_outlined),
                label: const Text('End Session'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.growthTeal,
                  foregroundColor: Colors.black,
                ),
              ),
              OutlinedButton.icon(
                onPressed: state.isActionBusy
                    ? null
                    : () async {
                        final ok = await controller.cancelFocusSession();
                        if (ok && context.mounted) Navigator.pop(context);
                      },
                icon: const Icon(Icons.close, color: Colors.white70),
                label: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRestrictionDetailsPanel(FocusSessionState state) {
    final restriction = state.activeRestriction;
    final status =
        restriction?.enforcementStatus ?? RestrictionEnforcementStatus.inactive;

    final (Color badgeColor, String badgeLabel) = switch (status) {
      RestrictionEnforcementStatus.active => (
          AppTheme.growthTeal,
          'Restrictions Active',
        ),
      RestrictionEnforcementStatus.paused => (
          AppTheme.streakAmber,
          'Paused (Restrictions Released)',
        ),
      RestrictionEnforcementStatus.permissionDenied => (
          AppTheme.alertRed,
          'Running Without Blocking (Permission Denied)',
        ),
      RestrictionEnforcementStatus.requiresEntitlement => (
          AppTheme.streakAmber,
          'Running Without Blocking (iOS Entitlement Required)',
        ),
      RestrictionEnforcementStatus.unsupported => (
          Colors.lightBlueAccent,
          'Running Without Blocking (Unsupported on Platform)',
        ),
      RestrictionEnforcementStatus.error => (
          AppTheme.alertRed,
          'Restriction Error (Timer Running Safely)',
        ),
      RestrictionEnforcementStatus.inactive => (
          Colors.white54,
          'No App Blocking Active',
        ),
    };

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Distraction Control Status',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          if (state.recoveryMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              state.recoveryMessage!,
              style: const TextStyle(color: AppTheme.streakAmber, fontSize: 12),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                color: badgeColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            restriction?.statusMessage.isNotEmpty == true
                ? restriction!.statusMessage
                : 'Timer is running with your selected focus profile.',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _countBox(
                  'Blocked Apps',
                  '${restriction?.blockedAppIds.length ?? 0}',
                  AppTheme.alertRed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _countBox(
                  'Allowed Apps',
                  '${restriction?.allowedAppIds.length ?? 0}',
                  AppTheme.growthTeal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countBox(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
