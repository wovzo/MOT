import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../../timer/data/repositories/study_session_repository.dart';
import '../../data/datasources/focus_profile_local_datasource.dart';
import '../../data/repositories/focus_profile_repository_impl.dart';
import '../../data/services/method_channel_app_restriction_service.dart';
import '../../data/services/web_app_restriction_service.dart';
import '../../domain/entities/focus_profile.dart';
import '../../domain/entities/focus_restriction_state.dart';
import '../../domain/entities/installed_app_info.dart';
import '../../domain/repositories/app_restriction_service.dart';
import '../../domain/repositories/focus_profile_repository.dart';

final focusProfileLocalDataSourceProvider =
    Provider<FocusProfileLocalDataSource>(
  (ref) => FocusProfileLocalDataSource(),
);

final focusProfileRepositoryProvider = Provider<FocusProfileRepository>((ref) {
  return FocusProfileRepositoryImpl(
    ref.watch(focusProfileLocalDataSourceProvider),
  );
});

final appRestrictionServiceProvider = Provider<AppRestrictionService>((ref) {
  if (kIsWeb) {
    return WebAppRestrictionService();
  }
  return MethodChannelAppRestrictionService();
});

final focusStudySessionRepositoryProvider =
    Provider<StudySessionRepository>((ref) {
  return StudySessionRepository(ref.watch(networkClientProvider));
});

final focusPlatformCapabilitiesProvider =
    FutureProvider<FocusPlatformCapabilities>((ref) async {
  return ref.watch(appRestrictionServiceProvider).getPlatformCapabilities();
});

final installedAppsProvider =
    FutureProvider<List<InstalledAppInfo>>((ref) async {
  final service = ref.watch(appRestrictionServiceProvider);
  final caps = await service.getPlatformCapabilities();
  if (!caps.canDiscoverApps) {
    return const [];
  }
  return service.getInstalledApps();
});

class FocusProfilesNotifier
    extends StateNotifier<AsyncValue<List<FocusProfile>>> {
  final FocusProfileRepository _repository;

  FocusProfilesNotifier(this._repository) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    state = const AsyncValue.loading();
    try {
      final list = await _repository.getProfiles();
      state = AsyncValue.data(list);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> saveProfile(FocusProfile profile) async {
    await _repository.saveProfile(profile);
    final list = await _repository.getProfiles();
    state = AsyncValue.data(list);
  }

  Future<void> deleteProfile(String profileId) async {
    await _repository.deleteProfile(profileId);
    final list = await _repository.getProfiles();
    state = AsyncValue.data(list);
  }

  Future<void> toggleEnabled(String profileId, bool isEnabled) async {
    await _repository.toggleProfileEnabled(profileId, isEnabled);
    final list = await _repository.getProfiles();
    state = AsyncValue.data(list);
  }
}

final focusProfilesProvider = StateNotifierProvider<FocusProfilesNotifier,
    AsyncValue<List<FocusProfile>>>((ref) {
  return FocusProfilesNotifier(ref.watch(focusProfileRepositoryProvider));
});

class FocusSessionState {
  final FocusLifecyclePhase lifecyclePhase;
  final StudySession? activeSession;
  final ActiveRestrictionState? activeRestriction;
  final FocusPlatformCapabilities? capabilities;
  final int elapsedSeconds;
  final bool isLoading;
  final bool isActionBusy;
  final String? errorMessage;
  final String? recoveryMessage;

  const FocusSessionState({
    this.lifecyclePhase = FocusLifecyclePhase.idle,
    this.activeSession,
    this.activeRestriction,
    this.capabilities,
    this.elapsedSeconds = 0,
    this.isLoading = false,
    this.isActionBusy = false,
    this.errorMessage,
    this.recoveryMessage,
  });

  bool get hasActiveSession =>
      activeSession != null &&
      !activeSession!.isCompleted &&
      !activeSession!.isCancelled;

  FocusSessionState copyWith({
    FocusLifecyclePhase? lifecyclePhase,
    StudySession? activeSession,
    bool clearActiveSession = false,
    ActiveRestrictionState? activeRestriction,
    bool clearActiveRestriction = false,
    FocusPlatformCapabilities? capabilities,
    int? elapsedSeconds,
    bool? isLoading,
    bool? isActionBusy,
    String? errorMessage,
    bool clearError = false,
    String? recoveryMessage,
    bool clearRecovery = false,
  }) {
    return FocusSessionState(
      lifecyclePhase: lifecyclePhase ?? this.lifecyclePhase,
      activeSession:
          clearActiveSession ? null : (activeSession ?? this.activeSession),
      activeRestriction: clearActiveRestriction
          ? null
          : (activeRestriction ?? this.activeRestriction),
      capabilities: capabilities ?? this.capabilities,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      isLoading: isLoading ?? this.isLoading,
      isActionBusy: isActionBusy ?? this.isActionBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      recoveryMessage:
          clearRecovery ? null : (recoveryMessage ?? this.recoveryMessage),
    );
  }
}

class FocusSessionController extends StateNotifier<FocusSessionState> {
  final FocusProfileRepository _profileRepository;
  final AppRestrictionService _restrictionService;
  final StudySessionRepository _studySessionRepository;

  Timer? _ticker;
  bool _autoCompleting = false;

  FocusSessionController({
    required FocusProfileRepository profileRepository,
    required AppRestrictionService restrictionService,
    required StudySessionRepository studySessionRepository,
    bool autoInitialize = true,
  })  : _profileRepository = profileRepository,
        _restrictionService = restrictionService,
        _studySessionRepository = studySessionRepository,
        super(const FocusSessionState(isLoading: true)) {
    if (autoInitialize) {
      initializeAndRecover();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  bool _canMoveTo(FocusLifecyclePhase next) {
    if (!FocusLifecycleTransitions.canTransition(state.lifecyclePhase, next)) {
      state = state.copyWith(
        errorMessage:
            'Invalid focus transition from ${state.lifecyclePhase.name} to ${next.name}.',
      );
      return false;
    }
    return true;
  }

  Future<void> initializeAndRecover() async {
    if (!_canMoveTo(FocusLifecyclePhase.recovering)) return;
    state = state.copyWith(
      lifecyclePhase: FocusLifecyclePhase.recovering,
      isLoading: true,
      clearError: true,
    );
    try {
      final caps = await _restrictionService.getPlatformCapabilities();
      final persistedRestriction =
          await _profileRepository.getActiveRestrictionState();
      final nativeStatus = await _restrictionService.getRestrictionStatus();
      final activeSession = await _studySessionRepository.getActiveSession();

      String? recoveryNotice;
      ActiveRestrictionState? resolvedRestriction = persistedRestriction;

      if (activeSession == null ||
          activeSession.isCompleted ||
          activeSession.isCancelled) {
        if (persistedRestriction != null || nativeStatus.isEnforced) {
          await _restrictionService.recoverStaleState();
          await _restrictionService.stopRestrictions(
              sessionId: persistedRestriction?.sessionId);
          await _profileRepository.saveActiveRestrictionState(null);
          resolvedRestriction = null;
          recoveryNotice =
              'Cleared leftover focus restrictions from a previous interrupted session.';
        }
        _ticker?.cancel();
        state = FocusSessionState(
          lifecyclePhase: FocusLifecyclePhase.idle,
          capabilities: caps,
          isLoading: false,
          recoveryMessage: recoveryNotice,
        );
        return;
      }

      if (activeSession.isPaused) {
        if (nativeStatus.isEnforced ||
            persistedRestriction?.enforcementStatus ==
                RestrictionEnforcementStatus.active) {
          await _restrictionService.pauseRestrictions(
              sessionId: activeSession.id);
          await _restrictionService.stopRestrictions(
              sessionId: activeSession.id);
          if (persistedRestriction != null) {
            resolvedRestriction = persistedRestriction.copyWith(
              enforcementStatus: RestrictionEnforcementStatus.paused,
              statusMessage:
                  'Recovered paused session; platform restrictions released.',
            );
            await _profileRepository
                .saveActiveRestrictionState(resolvedRestriction);
          }
          recoveryNotice =
              'Recovered paused session and ensured restrictions are released.';
        }
        _ticker?.cancel();
        state = FocusSessionState(
          lifecyclePhase: FocusLifecyclePhase.paused,
          activeSession: activeSession,
          activeRestriction: resolvedRestriction,
          capabilities: caps,
          elapsedSeconds: activeSession.computeElapsedSeconds(),
          isLoading: false,
          recoveryMessage: recoveryNotice,
        );
        return;
      }

      // Active running session recovery: compare timer vs native restriction status
      var phase = FocusLifecyclePhase.active;
      if (resolvedRestriction != null &&
          resolvedRestriction.enforcementStatus ==
              RestrictionEnforcementStatus.active &&
          !nativeStatus.isEnforced) {
        final downgradedStatus =
            nativeStatus.status == RestrictionEnforcementStatus.permissionDenied
                ? RestrictionEnforcementStatus.permissionDenied
                : RestrictionEnforcementStatus.error;
        phase = downgradedStatus ==
                RestrictionEnforcementStatus.permissionDenied
            ? FocusLifecyclePhase.permissionRequired
            : FocusLifecyclePhase.restrictionFailed;
        resolvedRestriction = resolvedRestriction.copyWith(
          enforcementStatus: downgradedStatus,
          statusMessage:
              'Restrictions are no longer active (${nativeStatus.message}). Study timer continues running.',
        );
        await _profileRepository
            .saveActiveRestrictionState(resolvedRestriction);
        recoveryNotice =
            'Study session restored; native restrictions were inactive and were not auto-restarted.';
      } else if (resolvedRestriction != null) {
        phase = _phaseFromEnforcement(resolvedRestriction.enforcementStatus);
      } else {
        phase = caps.isReadyToEnforce
            ? FocusLifecyclePhase.restrictionUnavailable
            : _phaseFromCapability(caps.status);
      }

      final elapsed = activeSession.computeElapsedSeconds();
      state = FocusSessionState(
        lifecyclePhase: phase,
        activeSession: activeSession,
        activeRestriction: resolvedRestriction,
        capabilities: caps,
        elapsedSeconds: elapsed,
        isLoading: false,
        recoveryMessage: recoveryNotice,
      );
      _startTicker();
    } catch (e) {
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.idle,
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> refreshCapabilities() async {
    final caps = await _restrictionService.getPlatformCapabilities();
    state = state.copyWith(capabilities: caps);
  }

  Future<bool> startFocusSession({
    required FocusProfile profile,
    String? subjectId,
    int? durationMinutesOverride,
    String? studyModeOverride,
  }) async {
    if (state.hasActiveSession ||
        state.isActionBusy ||
        state.lifecyclePhase == FocusLifecyclePhase.preparing ||
        state.lifecyclePhase == FocusLifecyclePhase.starting) {
      state = state.copyWith(
        errorMessage: 'A focus session is already active.',
      );
      return false;
    }

    final validationError = profile.validate();
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      return false;
    }

    if (!_canMoveTo(FocusLifecyclePhase.preparing)) return false;
    state = state.copyWith(
      lifecyclePhase: FocusLifecyclePhase.preparing,
      isActionBusy: true,
      clearError: true,
      clearRecovery: true,
    );

    try {
      final durationMinutes =
          durationMinutesOverride ?? profile.defaultDurationMinutes;
      final studyMode = studyModeOverride ?? profile.studyMode;
      final caps = await _restrictionService.getPlatformCapabilities();

      if (!_canMoveTo(FocusLifecyclePhase.starting)) {
        state = state.copyWith(isActionBusy: false);
        return false;
      }
      state = state.copyWith(lifecyclePhase: FocusLifecyclePhase.starting);

      final targetSeconds =
          studyMode == 'Normal' ? null : durationMinutes * 60;

      final session = await _studySessionRepository.startSession(
        profile.name,
        subjectId: subjectId,
        studyMode: studyMode,
        targetDurationSeconds: targetSeconds,
      );

      late RestrictionActivationResult activation;
      if (profile.blockedAppIds.isEmpty) {
        activation = RestrictionActivationResult(
          status: caps.isReadyToEnforce
              ? RestrictionEnforcementStatus.inactive
              : _mapCapabilityToEnforcement(caps.status),
          isEnforced: false,
          message:
              'Timer started with no blocked apps configured in this profile.',
        );
      } else {
        activation = await _restrictionService.startRestrictions(
          sessionId: session.id,
          blockedAppIds: profile.blockedAppIds,
          allowedAppIds: profile.allowedAppIds,
          strictMode: profile.strictMode,
        );
        if (activation.isEnforced) {
          final verified = await _restrictionService.getRestrictionStatus();
          if (!verified.isEnforced) {
            activation = RestrictionActivationResult(
              status: verified.status == RestrictionEnforcementStatus.inactive
                  ? RestrictionEnforcementStatus.error
                  : verified.status,
              isEnforced: false,
              message: verified.message.isNotEmpty
                  ? verified.message
                  : 'Native host did not confirm active restrictions. Timer running without blocking.',
            );
          }
        }
      }

      final nextPhase = activation.isEnforced
          ? FocusLifecyclePhase.active
          : _phaseFromEnforcement(activation.status);

      final restrictionState = ActiveRestrictionState(
        sessionId: session.id,
        profileId: profile.id,
        profileName: profile.name,
        studyMode: studyMode,
        strictMode: profile.strictMode,
        blockedAppIds: profile.blockedAppIds,
        allowedAppIds: profile.allowedAppIds,
        enforcementStatus: activation.status,
        startedAt: session.startTime,
        targetDurationMinutes: durationMinutes,
        statusMessage: activation.message,
      );

      await _profileRepository.saveActiveRestrictionState(restrictionState);
      _autoCompleting = false;
      _startTicker();

      state = FocusSessionState(
        lifecyclePhase: nextPhase,
        activeSession: session,
        activeRestriction: restrictionState,
        capabilities: caps,
        elapsedSeconds: session.computeElapsedSeconds(),
        isLoading: false,
        isActionBusy: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.idle,
        isActionBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> pauseFocusSession() async {
    final session = state.activeSession;
    if (session == null || session.isPaused || state.isActionBusy) return;
    if (!_canMoveTo(FocusLifecyclePhase.paused)) return;

    state = state.copyWith(isActionBusy: true, clearError: true);
    try {
      final pausedSession =
          await _studySessionRepository.pauseSession(session.id);

      String pauseMessage = 'Session paused; platform restrictions released.';
      String? pauseError;
      try {
        final pauseRes =
            await _restrictionService.pauseRestrictions(sessionId: session.id);
        final verified = await _restrictionService.getRestrictionStatus();
        if (pauseRes.isEnforced || verified.isEnforced) {
          await _restrictionService.recoverStaleState();
          await _restrictionService.stopRestrictions(sessionId: session.id);
          pauseError =
              'Restriction release required fallback cleanup; restrictions cleared.';
        }
      } catch (_) {
        await _restrictionService.recoverStaleState();
        await _restrictionService.stopRestrictions(sessionId: session.id);
        pauseError =
            'Failed to release restrictions normally; fallback stop applied.';
      }

      ActiveRestrictionState? updatedRestriction = state.activeRestriction;
      if (updatedRestriction != null) {
        updatedRestriction = updatedRestriction.copyWith(
          enforcementStatus: RestrictionEnforcementStatus.paused,
          statusMessage: pauseError ?? pauseMessage,
        );
        await _profileRepository.saveActiveRestrictionState(updatedRestriction);
      }

      _ticker?.cancel();
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.paused,
        activeSession: pausedSession,
        activeRestriction: updatedRestriction,
        elapsedSeconds: pausedSession.computeElapsedSeconds(),
        isActionBusy: false,
        errorMessage: pauseError,
      );
    } catch (e) {
      state = state.copyWith(
        isActionBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<void> resumeFocusSession() async {
    final session = state.activeSession;
    if (session == null || !session.isPaused || state.isActionBusy) return;
    if (!_canMoveTo(FocusLifecyclePhase.resuming)) return;

    state = state.copyWith(
      lifecyclePhase: FocusLifecyclePhase.resuming,
      isActionBusy: true,
      clearError: true,
    );
    try {
      final caps = await _restrictionService.getPlatformCapabilities();
      final resumedSession =
          await _studySessionRepository.resumeSession(session.id);

      ActiveRestrictionState? updatedRestriction = state.activeRestriction;
      var nextPhase = FocusLifecyclePhase.restrictionUnavailable;

      if (updatedRestriction != null &&
          updatedRestriction.blockedAppIds.isNotEmpty) {
        RestrictionActivationResult result;
        try {
          result = await _restrictionService.resumeRestrictions(
            sessionId: resumedSession.id,
            blockedAppIds: updatedRestriction.blockedAppIds,
            allowedAppIds: updatedRestriction.allowedAppIds,
            strictMode: updatedRestriction.strictMode,
          );
          if (result.isEnforced) {
            final verified = await _restrictionService.getRestrictionStatus();
            if (!verified.isEnforced) {
              result = RestrictionActivationResult(
                status: verified.status == RestrictionEnforcementStatus.inactive
                    ? RestrictionEnforcementStatus.error
                    : verified.status,
                isEnforced: false,
                message: verified.message.isNotEmpty
                    ? verified.message
                    : 'Restrictions could not be verified after resume; timer continues without blocking.',
              );
            }
          }
        } catch (e) {
          result = RestrictionActivationResult(
            status: RestrictionEnforcementStatus.error,
            isEnforced: false,
            message:
                'Failed to reactivate restrictions ($e). Timer continues without blocking.',
          );
        }

        updatedRestriction = updatedRestriction.copyWith(
          enforcementStatus: result.status,
          statusMessage: result.message,
        );
        await _profileRepository.saveActiveRestrictionState(updatedRestriction);
        nextPhase = result.isEnforced
            ? FocusLifecyclePhase.active
            : _phaseFromEnforcement(result.status);
      } else {
        nextPhase = caps.isReadyToEnforce
            ? FocusLifecyclePhase.restrictionUnavailable
            : _phaseFromCapability(caps.status);
        if (updatedRestriction != null) {
          updatedRestriction = updatedRestriction.copyWith(
            enforcementStatus: _mapCapabilityToEnforcement(caps.status),
            statusMessage: caps.isReadyToEnforce
                ? 'Timer resumed with no blocked apps configured.'
                : caps.explanation,
          );
          await _profileRepository
              .saveActiveRestrictionState(updatedRestriction);
        }
      }

      _startTicker();
      state = state.copyWith(
        lifecyclePhase: nextPhase,
        capabilities: caps,
        activeSession: resumedSession,
        activeRestriction: updatedRestriction,
        elapsedSeconds: resumedSession.computeElapsedSeconds(),
        isActionBusy: false,
      );
    } catch (e) {
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.paused,
        isActionBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<bool> endFocusSession() async {
    if (state.lifecyclePhase == FocusLifecyclePhase.completed ||
        state.lifecyclePhase == FocusLifecyclePhase.idle) {
      return true;
    }
    if (state.lifecyclePhase == FocusLifecyclePhase.completing ||
        state.isActionBusy) {
      return false;
    }
    final session = state.activeSession;
    if (session == null) {
      await _restrictionService.stopRestrictions();
      await _profileRepository.saveActiveRestrictionState(null);
      state = state.copyWith(lifecyclePhase: FocusLifecyclePhase.idle);
      return true;
    }
    if (!_canMoveTo(FocusLifecyclePhase.completing)) return false;

    state = state.copyWith(
      lifecyclePhase: FocusLifecyclePhase.completing,
      isActionBusy: true,
      clearError: true,
    );
    try {
      await _restrictionService.stopRestrictions(sessionId: session.id);
      await _profileRepository.saveActiveRestrictionState(null);
      await _studySessionRepository.endSession(session.id);
      _ticker?.cancel();
      state = FocusSessionState(
        lifecyclePhase: FocusLifecyclePhase.completed,
        capabilities: state.capabilities,
        isLoading: false,
        isActionBusy: false,
      );
      return true;
    } catch (e) {
      await _restrictionService.recoverStaleState();
      await _restrictionService.stopRestrictions(sessionId: session.id);
      await _profileRepository.saveActiveRestrictionState(null);
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.completed,
        clearActiveSession: true,
        clearActiveRestriction: true,
        isActionBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> cancelFocusSession() async {
    if (state.lifecyclePhase == FocusLifecyclePhase.cancelled ||
        state.lifecyclePhase == FocusLifecyclePhase.idle) {
      return true;
    }
    if (state.lifecyclePhase == FocusLifecyclePhase.cancelling ||
        state.isActionBusy) {
      return false;
    }
    final session = state.activeSession;
    if (session == null) {
      await _restrictionService.stopRestrictions();
      await _profileRepository.saveActiveRestrictionState(null);
      state = state.copyWith(lifecyclePhase: FocusLifecyclePhase.idle);
      return true;
    }
    if (!_canMoveTo(FocusLifecyclePhase.cancelling)) return false;

    state = state.copyWith(
      lifecyclePhase: FocusLifecyclePhase.cancelling,
      isActionBusy: true,
      clearError: true,
    );
    try {
      await _restrictionService.stopRestrictions(sessionId: session.id);
      await _profileRepository.saveActiveRestrictionState(null);
      await _studySessionRepository.cancelSession(session.id);
      _ticker?.cancel();
      state = FocusSessionState(
        lifecyclePhase: FocusLifecyclePhase.cancelled,
        capabilities: state.capabilities,
        isLoading: false,
        isActionBusy: false,
      );
      return true;
    } catch (e) {
      await _restrictionService.recoverStaleState();
      await _restrictionService.stopRestrictions(sessionId: session.id);
      await _profileRepository.saveActiveRestrictionState(null);
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.cancelled,
        clearActiveSession: true,
        clearActiveRestriction: true,
        isActionBusy: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> emergencyReleaseRestrictions() async {
    final sessionId =
        state.activeSession?.id ?? state.activeRestriction?.sessionId;
    await _restrictionService.recoverStaleState();
    await _restrictionService.stopRestrictions(sessionId: sessionId);
    await _profileRepository.saveActiveRestrictionState(null);
    if (state.activeRestriction != null) {
      state = state.copyWith(
        lifecyclePhase: FocusLifecyclePhase.restrictionUnavailable,
        activeRestriction: state.activeRestriction!.copyWith(
          enforcementStatus: RestrictionEnforcementStatus.inactive,
          statusMessage:
              'Restrictions released via emergency exit. Study timer remains active.',
        ),
      );
    }
  }

  void recalculateFromTimestamps() {
    final session = state.activeSession;
    if (session == null) return;
    final elapsed = session.computeElapsedSeconds();
    state = state.copyWith(elapsedSeconds: elapsed);
    _checkNaturalCompletion(session, elapsed);
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final session = state.activeSession;
      if (session == null || session.isPaused) return;
      final elapsed = session.computeElapsedSeconds();
      state = state.copyWith(elapsedSeconds: elapsed);
      _checkNaturalCompletion(session, elapsed);
    });
  }

  void _checkNaturalCompletion(StudySession session, int elapsed) {
    final target = session.targetDurationSeconds;
    if (target != null &&
        target > 0 &&
        elapsed >= target &&
        !_autoCompleting &&
        state.lifecyclePhase != FocusLifecyclePhase.completing &&
        state.lifecyclePhase != FocusLifecyclePhase.completed) {
      _autoCompleting = true;
      endFocusSession();
    }
  }

  FocusLifecyclePhase _phaseFromEnforcement(
      RestrictionEnforcementStatus status) {
    switch (status) {
      case RestrictionEnforcementStatus.active:
        return FocusLifecyclePhase.active;
      case RestrictionEnforcementStatus.paused:
        return FocusLifecyclePhase.paused;
      case RestrictionEnforcementStatus.permissionDenied:
        return FocusLifecyclePhase.permissionRequired;
      case RestrictionEnforcementStatus.error:
        return FocusLifecyclePhase.restrictionFailed;
      case RestrictionEnforcementStatus.inactive:
      case RestrictionEnforcementStatus.requiresEntitlement:
      case RestrictionEnforcementStatus.unsupported:
        return FocusLifecyclePhase.restrictionUnavailable;
    }
  }

  FocusLifecyclePhase _phaseFromCapability(PlatformCapabilityStatus status) {
    switch (status) {
      case PlatformCapabilityStatus.permissionRequired:
        return FocusLifecyclePhase.permissionRequired;
      case PlatformCapabilityStatus.requiresEntitlement:
      case PlatformCapabilityStatus.unsupported:
      case PlatformCapabilityStatus.supported:
      case PlatformCapabilityStatus.supportedWithLimitations:
        return FocusLifecyclePhase.restrictionUnavailable;
    }
  }

  RestrictionEnforcementStatus _mapCapabilityToEnforcement(
      PlatformCapabilityStatus status) {
    switch (status) {
      case PlatformCapabilityStatus.requiresEntitlement:
        return RestrictionEnforcementStatus.requiresEntitlement;
      case PlatformCapabilityStatus.permissionRequired:
        return RestrictionEnforcementStatus.permissionDenied;
      case PlatformCapabilityStatus.unsupported:
        return RestrictionEnforcementStatus.unsupported;
      case PlatformCapabilityStatus.supported:
      case PlatformCapabilityStatus.supportedWithLimitations:
        return RestrictionEnforcementStatus.inactive;
    }
  }
}

final focusSessionControllerProvider =
    StateNotifierProvider<FocusSessionController, FocusSessionState>((ref) {
  return FocusSessionController(
    profileRepository: ref.watch(focusProfileRepositoryProvider),
    restrictionService: ref.watch(appRestrictionServiceProvider),
    studySessionRepository: ref.watch(focusStudySessionRepositoryProvider),
  );
});
