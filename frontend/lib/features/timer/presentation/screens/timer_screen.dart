import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../camera/domain/entities/camera_state.dart';
import '../../../camera/presentation/providers/camera_controller_provider.dart';
import '../../../camera/presentation/providers/presence_detection_provider.dart';
import '../../../camera/presentation/widgets/camera_controls_widget.dart';
import '../../../camera/presentation/widgets/camera_preview_widget.dart';
import '../../../camera/presentation/widgets/focus_summary_sheet.dart';
import '../../../camera/presentation/widgets/verified_focus_panel.dart';
import '../../data/local/timer_local_store.dart';
import '../../data/models/study_session_model.dart';
import '../../data/repositories/study_session_repository.dart';
import '../../../daily_goals/presentation/screens/daily_goals_screen.dart';
import '../../../focus_mode/presentation/screens/focus_mode_screen.dart';
import '../../../subjects/presentation/providers/subjects_provider.dart';

class TimerScreen extends ConsumerStatefulWidget {
  final StudySessionRepository? repository;

  const TimerScreen({super.key, this.repository});

  @override
  ConsumerState<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends ConsumerState<TimerScreen>
    with WidgetsBindingObserver {
  late final StudySessionRepository _repository;
  List<StudySession> _sessions = [];
  List<SubjectStudyTotal> _subjectTotals = [];
  bool _isLoading = true;
  bool _isActionLoading = false;
  int _pendingSyncCount = 0;
  bool _authExpiredForSync = false;

  StudySession? _activeSession;
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isRunning = false;

  // Study Modes: Normal, Pomodoro, DeepFocus, Exam
  String _selectedMode = 'Normal';
  int _pomodoroMinutes = 25;
  int _pomodoroBreakMinutes = 5;

  // Break tracking (Pomodoro)
  TimerBreakState _breakState = const TimerBreakState();
  int _breakRemainingSeconds = 0;

  String? _selectedSubjectId;
  final TextEditingController _titleController =
      TextEditingController(text: 'Focus Session');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository = widget.repository ??
        StudySessionRepository(ref.read(networkClientProvider));
    _loadSessions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _titleController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(focusCameraProvider.notifier).handleAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _recalculateFromTimestamps();
      _syncActiveSession();
      _flushSyncQueue();
    }
  }

  void _recalculateFromTimestamps() {
    if (!mounted) return;
    if (_breakState.isOnBreak) {
      final elapsedBreak = _breakState.computeCurrentBreakElapsed();
      final rem = _breakState.breakDurationSeconds - elapsedBreak;
      setState(() {
        _breakRemainingSeconds = rem > 0 ? rem : 0;
      });
      return;
    }
    if (_activeSession == null) return;
    final actual = _activeSession!.computeElapsedSeconds();
    setState(() {
      _elapsedSeconds = _computeDisplaySeconds(_activeSession!, actual);
    });
  }

  int _computeDisplaySeconds(StudySession session, int actualElapsed) {
    if (session.studyMode == 'Pomodoro' &&
        session.targetDurationSeconds != null &&
        session.targetDurationSeconds! > 0) {
      final remaining = session.targetDurationSeconds! - actualElapsed;
      return remaining > 0 ? remaining : 0;
    }
    return actualElapsed;
  }

  Future<void> _flushSyncQueue() async {
    try {
      final result = await _repository.flushPendingSync();
      final count = await _repository.getPendingSyncCount();
      if (!mounted) return;
      setState(() {
        _pendingSyncCount = count;
        _authExpiredForSync = result.authExpired;
      });
      if (result.syncedCount > 0) {
        _loadSessions(skipFlush: true);
      }
    } catch (_) {}
  }

  Future<void> _syncActiveSession() async {
    if (_activeSession == null || _isActionLoading) return;
    try {
      final active = await _repository.getActiveSession();
      if (!mounted) return;
      if (active != null) {
        final actual = active.computeElapsedSeconds();
        setState(() {
          _activeSession = active;
          _selectedMode = active.studyMode;
          _elapsedSeconds = _computeDisplaySeconds(active, actual);
          _isRunning = !active.isPaused && !_breakState.isOnBreak;
        });
        if (_isRunning || _breakState.isOnBreak) {
          _startTimer();
        } else {
          _timer?.cancel();
        }
      } else {
        setState(() {
          _activeSession = null;
          _elapsedSeconds = 0;
          _isRunning = false;
        });
        _timer?.cancel();
        _loadSessions(skipFlush: true);
      }
    } catch (_) {}
  }

  Future<void> _loadSessions({bool skipFlush = false}) async {
    try {
      if (!skipFlush) {
        final syncRes = await _repository.flushPendingSync();
        _authExpiredForSync = syncRes.authExpired;
      }
      final activeSession = await _repository.getActiveSession();
      final sessions = await _repository.getStudySessions();
      final pendingCount = await _repository.getPendingSyncCount();
      final breakState = await _repository.localStore.getBreakState();
      final totals = await _repository.getSubjectTotals();

      if (!mounted) return;

      setState(() {
        _sessions = sessions;
        _pendingSyncCount = pendingCount;
        _breakState = breakState;
        _subjectTotals = totals;
        _isLoading = false;

        if (activeSession != null) {
          _timer?.cancel();
          _activeSession = activeSession;
          _titleController.text = activeSession.title;
          _selectedSubjectId = activeSession.subjectId;
          _selectedMode = activeSession.studyMode;
          final actual = activeSession.computeElapsedSeconds();
          _elapsedSeconds = _computeDisplaySeconds(activeSession, actual);

          if (breakState.isOnBreak) {
            final rem = breakState.breakDurationSeconds -
                breakState.computeCurrentBreakElapsed();
            _breakRemainingSeconds = rem > 0 ? rem : 0;
            _isRunning = false;
            _startTimer();
          } else {
            _isRunning = !activeSession.isPaused;
            if (_isRunning) {
              _startTimer();
            }
          }
        }
      });
      unawaited(ref
          .read(presenceDetectionProvider.notifier)
          .recoverForStudySession(activeSession));
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load sessions: $message')),
      );
    }
  }

  Future<void> _startSession() async {
    if (_isActionLoading) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a session title.')),
      );
      return;
    }

    final targetSecs =
        _selectedMode == 'Pomodoro' ? _pomodoroMinutes * 60 : null;
    final breakSecs =
        _selectedMode == 'Pomodoro' ? _pomodoroBreakMinutes * 60 : null;

    setState(() => _isActionLoading = true);
    try {
      final session = await _repository.startSession(
        title,
        subjectId: _selectedSubjectId,
        studyMode: _selectedMode,
        targetDurationSeconds: targetSecs,
        breakDurationSeconds: breakSecs,
      );
      if (!mounted) return;
      final actual = session.computeElapsedSeconds();
      setState(() {
        _timer?.cancel();
        _activeSession = session;
        _breakState = const TimerBreakState();
        _elapsedSeconds = _computeDisplaySeconds(session, actual);
        _isRunning = true;
      });
      _startTimer();
      final presenceState = ref.read(presenceDetectionProvider);
      if (presenceState.isOptedIn) {
        final camState = ref.read(focusCameraProvider);
        unawaited(ref.read(presenceDetectionProvider.notifier).startDetection(
              sessionId: session.id,
              cameraController: camState.controller,
              isOptedIn: true,
            ));
      }
    } on ActiveSessionConflictException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          action: SnackBarAction(
            label: 'LOAD ACTIVE',
            onPressed: () => _loadSessions(skipFlush: true),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _togglePause() async {
    if (_activeSession == null || _isActionLoading || _breakState.isOnBreak) {
      return;
    }
    setState(() => _isActionLoading = true);
    try {
      if (_isRunning) {
        final updated = await _repository.pauseSession(_activeSession!.id);
        await ref.read(presenceDetectionProvider.notifier).pauseForTimer();
        if (!mounted) return;
        _timer?.cancel();
        final actual = updated.computeElapsedSeconds();
        setState(() {
          _activeSession = updated;
          _isRunning = false;
          _elapsedSeconds = _computeDisplaySeconds(updated, actual);
        });
      } else {
        final updated = await _repository.resumeSession(_activeSession!.id);
        await ref.read(presenceDetectionProvider.notifier).resumeFromTimer(
              cameraController: ref.read(focusCameraProvider).controller,
            );
        if (!mounted) return;
        final actual = updated.computeElapsedSeconds();
        setState(() {
          _activeSession = updated;
          _isRunning = true;
          _elapsedSeconds = _computeDisplaySeconds(updated, actual);
        });
        _startTimer();
      }
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _togglePomodoroBreak() async {
    if (_activeSession == null || _isActionLoading) return;
    setState(() => _isActionLoading = true);
    try {
      if (!_breakState.isOnBreak) {
        // Pause study session while on break so study time & break time stay separate
        var session = _activeSession!;
        if (_isRunning) {
          session = await _repository.pauseSession(session.id);
        }
        final breakDuration =
            session.breakDurationSeconds ?? (_pomodoroBreakMinutes * 60);
        final newBreak = TimerBreakState(
          isOnBreak: true,
          breakStartedAt: DateTime.now(),
          accumulatedBreakSeconds: _breakState.accumulatedBreakSeconds,
          breakDurationSeconds: breakDuration,
        );
        await _repository.localStore.saveBreakState(newBreak);
        if (!mounted) return;
        setState(() {
          _activeSession = session;
          _isRunning = false;
          _breakState = newBreak;
          _breakRemainingSeconds = breakDuration;
        });
        _startTimer();
      } else {
        final elapsedBreak = _breakState.computeCurrentBreakElapsed();
        final totalBreak =
            _breakState.accumulatedBreakSeconds + elapsedBreak;
        final newBreak = TimerBreakState(
          isOnBreak: false,
          accumulatedBreakSeconds: totalBreak,
          breakDurationSeconds: _breakState.breakDurationSeconds,
        );
        await _repository.localStore.saveBreakState(newBreak);
        final resumed = await _repository.resumeSession(_activeSession!.id);
        if (!mounted) return;
        final actual = resumed.computeElapsedSeconds();
        setState(() {
          _breakState = newBreak;
          _breakRemainingSeconds = 0;
          _activeSession = resumed.copyWith(accumulatedBreakSeconds: totalBreak);
          _isRunning = true;
          _elapsedSeconds = _computeDisplaySeconds(_activeSession!, actual);
        });
        _startTimer();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _endSession() async {
    if (_activeSession == null || _isActionLoading) return;
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _isActionLoading = true;
    });

    final totalBreak = _breakState.accumulatedBreakSeconds +
        _breakState.computeCurrentBreakElapsed();
    final cameraNotifier = ref.read(focusCameraProvider.notifier);
    final cameraState = ref.read(focusCameraProvider);
    final wasCameraEnabled = cameraState.wasEnabledInSession;
    final cameraSeconds = cameraState.computeTotalCameraSeconds();
    final session = _activeSession!;
    final presenceStateBeforeEnd = ref.read(presenceDetectionProvider);
    final wasVerifiedFocusUsed = presenceStateBeforeEnd.isOptedIn ||
        presenceStateBeforeEnd.events.isNotEmpty;
    await cameraNotifier.disableCamera();
    final summary =
        await ref.read(presenceDetectionProvider.notifier).finalizeSession(
              sessionId: session.id,
              sessionStart: session.startTime,
            );

    try {
      await _repository.endSession(
        _activeSession!.id,
        accumulatedBreakSeconds: totalBreak,
        wasCameraEnabled: wasCameraEnabled,
        cameraEnabledSeconds: cameraSeconds,
      );
      cameraNotifier.resetSessionMetadata();
      final pending = await _repository.getPendingSyncCount();
      if (!mounted) return;
      setState(() {
        _activeSession = null;
        _breakState = const TimerBreakState();
        _breakRemainingSeconds = 0;
        _elapsedSeconds = 0;
        _pendingSyncCount = pending;
      });
      _loadSessions(skipFlush: true);
      if (summary != null && !summary.isCancelled && wasVerifiedFocusUsed) {
        unawaited(FocusSummarySheet.show(
          context,
          summary: summary,
          sessionTitle: session.title,
        ));
      }
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _cancelSession() async {
    if (_activeSession == null || _isActionLoading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1B3A),
        title: const Text('Discard Session?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'This will cancel the current study session without saving study time or awarding XP.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Studying'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _isActionLoading = true;
    });

    try {
      await ref.read(focusCameraProvider.notifier).disableCamera();
      ref.read(focusCameraProvider.notifier).resetSessionMetadata();
      await ref.read(presenceDetectionProvider.notifier).finalizeSession(
            sessionId: _activeSession!.id,
            sessionStart: _activeSession!.startTime,
            isCancelled: true,
          );
      await _repository.cancelSession(_activeSession!.id);
      final pending = await _repository.getPendingSyncCount();
      if (!mounted) return;
      setState(() {
        _activeSession = null;
        _breakState = const TimerBreakState();
        _breakRemainingSeconds = 0;
        _elapsedSeconds = 0;
        _pendingSyncCount = pending;
      });
      _loadSessions(skipFlush: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_breakState.isOnBreak) {
        final rem = _breakState.breakDurationSeconds -
            _breakState.computeCurrentBreakElapsed();
        setState(() {
          _breakRemainingSeconds = rem > 0 ? rem : 0;
        });
        if (rem <= 0) {
          timer.cancel();
        }
        return;
      }
      if (_activeSession == null || !_isRunning) {
        timer.cancel();
        return;
      }
      final actual = _activeSession!.computeElapsedSeconds();
      final display = _computeDisplaySeconds(_activeSession!, actual);
      setState(() {
        _elapsedSeconds = display;
      });
      if (_activeSession!.studyMode == 'Pomodoro' && display <= 0) {
        timer.cancel();
        setState(() => _isRunning = false);
      }
    });
  }

  String _formatSeconds(int totalSeconds) {
    final hours = totalSeconds ~/ 3600;
    final minutes = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FocusCameraState>(focusCameraProvider, (previous, next) {
      if (previous?.status != next.status ||
          previous?.controller != next.controller) {
        unawaited(
          ref.read(presenceDetectionProvider.notifier).handleCameraStateChange(
                next,
                isSessionActive: _activeSession != null,
              ),
        );
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFF121026),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Focus Timer',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            key: const Key('timerFocusModeButton'),
            icon: const Icon(Icons.shield_outlined, color: Color(0xFF6C5CE7)),
            tooltip: 'Focus Mode',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const FocusModeScreen()),
              );
            },
          ),
          IconButton(
            key: const Key('timerDailyGoalButton'),
            icon: const Icon(Icons.flag_outlined, color: Color(0xFF00D9C0)),
            tooltip: 'Daily Goal',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DailyGoalsScreen()),
              );
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 800;
          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  children: [
                    if (_pendingSyncCount > 0 ||
                        (_activeSession != null && !_activeSession!.isSynced))
                      _buildSyncBanner(),
                    const SizedBox(height: 16),
                    if (isWide)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                children: [
                                  _buildTimerDisplay(),
                                  const SizedBox(height: 24),
                                  _buildControls(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            Expanded(
                              flex: 2,
                              child: Column(
                                children: [
                                  _buildCameraPanel(),
                                  const SizedBox(height: 12),
                                  VerifiedFocusPanel(
                                    activeSessionId: _activeSession?.id,
                                    activeSessionStart:
                                        _activeSession?.startTime,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      _buildTimerDisplay(),
                      const SizedBox(height: 24),
                      _buildControls(),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          children: [
                            _buildCameraPanel(),
                            const SizedBox(height: 12),
                            VerifiedFocusPanel(
                              activeSessionId: _activeSession?.id,
                              activeSessionStart: _activeSession?.startTime,
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_subjectTotals.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _buildSubjectTotalsStrip(),
                    ],
                    const SizedBox(height: 20),
                    const Divider(color: Colors.white24),
                    const Padding(
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'History',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    _buildHistoryList(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCameraPanel() {
    final cameraState = ref.watch(focusCameraProvider);
    final notifier = ref.read(focusCameraProvider.notifier);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B3A),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.videocam_outlined, color: Color(0xFF00D9C0), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Personal Focus Camera',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          CameraPreviewWidget(
            cameraState: cameraState,
            onToggleExpand: notifier.toggleExpanded,
            onEnableCamera: notifier.enableCamera,
            onOpenSettings: notifier.openSettings,
          ),
          const SizedBox(height: 10),
          CameraControlsWidget(
            cameraState: cameraState,
            onToggleCamera: notifier.toggleCamera,
            onSwitchCamera: notifier.switchCamera,
          ),
        ],
      ),
    );
  }

  Widget _buildSyncBanner() {
    final text = _authExpiredForSync
        ? 'Session expired. Log in again to sync $_pendingSyncCount offline session(s).'
        : _pendingSyncCount > 0
            ? '$_pendingSyncCount offline session(s) pending sync'
            : 'Offline mode • Session saved locally';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off, color: Colors.amber, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.amber, fontSize: 12),
            ),
          ),
          if (_pendingSyncCount > 0)
            TextButton(
              onPressed: _flushSyncQueue,
              child: const Text('Sync Now', style: TextStyle(color: Color(0xFF00D9C0))),
            ),
        ],
      ),
    );
  }

  Widget _buildTimerDisplay() {
    final isBreak = _breakState.isOnBreak;
    final displaySeconds = isBreak ? _breakRemainingSeconds : _elapsedSeconds;
    final ringColor = isBreak
        ? const Color(0xFF00D9C0)
        : (_isRunning ? const Color(0xFF6C5CE7) : Colors.amber.shade700);
    final statusLabel = isBreak
        ? 'BREAK'
        : (_isRunning ? 'FOCUSING' : 'PAUSED');

    return Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ringColor, width: 8),
        boxShadow: [
          BoxShadow(
            color: ringColor.withValues(alpha: 0.2),
            blurRadius: 30,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _formatSeconds(displaySeconds),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 48,
                fontWeight: FontWeight.w300,
              ),
            ),
            if (_activeSession != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: ringColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: isBreak
                        ? const Color(0xFF00D9C0)
                        : (_isRunning ? const Color(0xFF00D9C0) : Colors.amber),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _activeSession!.studyMode,
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
              if (_activeSession?.subjectName != null &&
                  _activeSession!.subjectName!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  _activeSession!.subjectName!,
                  style: const TextStyle(
                    color: Color(0xFF00D9C0),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectPicker() {
    final subjectsAsync = ref.watch(subjectsProvider);
    return subjectsAsync.when(
      data: (subjects) {
        if (subjects.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Subject',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      label: const Text('General'),
                      selected: _selectedSubjectId == null,
                      onSelected: (_) {
                        setState(() => _selectedSubjectId = null);
                      },
                      selectedColor: const Color(0xFF6C5CE7),
                      backgroundColor: Colors.white12,
                      labelStyle: TextStyle(
                        color: _selectedSubjectId == null
                            ? Colors.white
                            : Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ...subjects.map((subject) {
                      final isSelected = _selectedSubjectId == subject.id;
                      Color chipColor = const Color(0xFF6C5CE7);
                      if (subject.colorHex.isNotEmpty) {
                        try {
                          final hex = subject.colorHex.replaceAll('#', '');
                          chipColor = Color(int.parse('FF$hex', radix: 16));
                        } catch (_) {}
                      }
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: ChoiceChip(
                          avatar: CircleAvatar(backgroundColor: chipColor, radius: 5),
                          label: Text(subject.name),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              _selectedSubjectId = selected ? subject.id : null;
                            });
                          },
                          selectedColor: chipColor.withValues(alpha: 0.35),
                          backgroundColor: Colors.white12,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildModeSelector() {
    const modes = ['Normal', 'Pomodoro', 'DeepFocus', 'Exam'];
    return Column(
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: modes.map((mode) {
            final selected = _selectedMode == mode;
            final label = switch (mode) {
              'Normal' => 'Stopwatch',
              'Pomodoro' => 'Pomodoro (${_pomodoroMinutes}m)',
              'DeepFocus' => 'Deep Focus',
              _ => mode,
            };
            return ChoiceChip(
              label: Text(label),
              selected: selected,
              onSelected: (val) {
                if (val) setState(() => _selectedMode = mode);
              },
              selectedColor: const Color(0xFF6C5CE7),
              backgroundColor: Colors.white12,
              labelStyle: TextStyle(
                color: selected ? Colors.white : Colors.white54,
                fontSize: 12,
              ),
            );
          }).toList(),
        ),
        if (_selectedMode == 'Pomodoro') ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _pomodoroPresetChip(25, 5),
              _pomodoroPresetChip(50, 10),
              _pomodoroPresetChip(15, 3),
            ],
          ),
        ],
      ],
    );
  }

  Widget _pomodoroPresetChip(int studyMins, int breakMins) {
    final selected =
        _pomodoroMinutes == studyMins && _pomodoroBreakMinutes == breakMins;
    return ChoiceChip(
      label: Text('${studyMins}m / ${breakMins}m break'),
      selected: selected,
      onSelected: (val) {
        if (val) {
          setState(() {
            _pomodoroMinutes = studyMins;
            _pomodoroBreakMinutes = breakMins;
          });
        }
      },
      selectedColor: const Color(0xFF00D9C0).withValues(alpha: 0.3),
      backgroundColor: Colors.white10,
      labelStyle: TextStyle(
        color: selected ? const Color(0xFF00D9C0) : Colors.white54,
        fontSize: 11,
      ),
    );
  }

  Widget _buildControls() {
    if (_activeSession == null) {
      return Column(
        children: [
          _buildModeSelector(),
          const SizedBox(height: 12),
          _buildSubjectPicker(),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: TextField(
              controller: _titleController,
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                hintText: 'What are you focusing on?',
                hintStyle: TextStyle(color: Colors.white54),
                border: InputBorder.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _isActionLoading ? null : _startSession,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6C5CE7),
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            child: _isActionLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'START FOCUS',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              key: const Key('pauseResumeButton'),
              onPressed: _isActionLoading || _breakState.isOnBreak
                  ? null
                  : _togglePause,
              iconSize: 48,
              color: _isActionLoading || _breakState.isOnBreak
                  ? Colors.white38
                  : Colors.white,
              icon: Icon(
                _isRunning ? Icons.pause_circle_filled : Icons.play_circle_filled,
              ),
            ),
            const SizedBox(width: 20),
            IconButton(
              key: const Key('stopButton'),
              onPressed: _isActionLoading ? null : _endSession,
              iconSize: 48,
              color: _isActionLoading
                  ? Colors.redAccent.withValues(alpha: 0.4)
                  : Colors.redAccent,
              icon: const Icon(Icons.stop_circle),
            ),
            const SizedBox(width: 16),
            IconButton(
              key: const Key('cancelSessionButton'),
              onPressed: _isActionLoading ? null : _cancelSession,
              tooltip: 'Discard Session',
              iconSize: 32,
              color: Colors.white54,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        if (_activeSession!.studyMode == 'Pomodoro') ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('pomodoroBreakButton'),
            onPressed: _isActionLoading ? null : _togglePomodoroBreak,
            icon: Icon(
              _breakState.isOnBreak ? Icons.play_arrow : Icons.coffee,
              color: const Color(0xFF00D9C0),
              size: 18,
            ),
            label: Text(
              _breakState.isOnBreak ? 'End Break & Resume' : 'Take Break',
              style: const TextStyle(color: Color(0xFF00D9C0)),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF00D9C0)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSubjectTotalsStrip() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Subject Totals',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _subjectTotals.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final t = _subjectTotals[idx];
                return Chip(
                  backgroundColor: const Color(0xFF1E1B3A),
                  label: Text(
                    '${t.subjectName}: ${t.totalMinutes}m (${t.todayMinutes}m today)',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList() {
    if (_isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: CircularProgressIndicator(color: Color(0xFF6C5CE7)),
        ),
      );
    }
    if (_sessions.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Text('No sessions yet.', style: TextStyle(color: Colors.white54)),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _sessions.length,
      itemBuilder: (context, index) {
        final session = _sessions[index];
        final hasSubject =
            session.subjectName != null && session.subjectName!.isNotEmpty;
        return ListTile(
          leading: Icon(
            session.isSynced ? Icons.timer : Icons.cloud_upload_outlined,
            color: session.isSynced ? const Color(0xFF00D9C0) : Colors.amber,
          ),
          title: Text(session.title, style: const TextStyle(color: Colors.white)),
          subtitle: Text(
            '${session.startTime.month}/${session.startTime.day} • ${session.durationMinutes} mins • ${session.studyMode}${hasSubject ? ' • ${session.subjectName}' : ''}',
            style: const TextStyle(color: Colors.white54),
          ),
          trailing: Icon(
            session.isSynced ? Icons.check_circle : Icons.schedule,
            color: session.isSynced ? const Color(0xFF00D9C0) : Colors.amber,
            size: 16,
          ),
        );
      },
    );
  }
}
