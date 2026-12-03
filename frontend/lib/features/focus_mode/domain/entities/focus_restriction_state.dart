enum FocusLifecyclePhase {
  idle,
  preparing,
  permissionRequired,
  starting,
  active,
  paused,
  resuming,
  completing,
  cancelling,
  restrictionUnavailable,
  restrictionFailed,
  recovering,
  completed,
  cancelled,
}

class FocusLifecycleTransitions {
  static const Map<FocusLifecyclePhase, Set<FocusLifecyclePhase>> _allowed = {
    FocusLifecyclePhase.idle: {
      FocusLifecyclePhase.preparing,
      FocusLifecyclePhase.recovering,
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.permissionRequired,
      FocusLifecyclePhase.restrictionUnavailable,
      FocusLifecyclePhase.restrictionFailed,
    },
    FocusLifecyclePhase.recovering: {
      FocusLifecyclePhase.idle,
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.permissionRequired,
      FocusLifecyclePhase.restrictionUnavailable,
      FocusLifecyclePhase.restrictionFailed,
    },
    FocusLifecyclePhase.preparing: {
      FocusLifecyclePhase.starting,
      FocusLifecyclePhase.permissionRequired,
      FocusLifecyclePhase.restrictionUnavailable,
      FocusLifecyclePhase.restrictionFailed,
      FocusLifecyclePhase.idle,
    },
    FocusLifecyclePhase.starting: {
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.permissionRequired,
      FocusLifecyclePhase.restrictionUnavailable,
      FocusLifecyclePhase.restrictionFailed,
      FocusLifecyclePhase.idle,
    },
    FocusLifecyclePhase.active: {
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.completing,
      FocusLifecyclePhase.cancelling,
      FocusLifecyclePhase.permissionRequired,
      FocusLifecyclePhase.restrictionFailed,
      FocusLifecyclePhase.restrictionUnavailable,
    },
    FocusLifecyclePhase.permissionRequired: {
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.resuming,
      FocusLifecyclePhase.completing,
      FocusLifecyclePhase.cancelling,
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.preparing,
      FocusLifecyclePhase.idle,
    },
    FocusLifecyclePhase.restrictionUnavailable: {
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.completing,
      FocusLifecyclePhase.cancelling,
      FocusLifecyclePhase.preparing,
      FocusLifecyclePhase.idle,
    },
    FocusLifecyclePhase.restrictionFailed: {
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.resuming,
      FocusLifecyclePhase.completing,
      FocusLifecyclePhase.cancelling,
      FocusLifecyclePhase.preparing,
      FocusLifecyclePhase.idle,
    },
    FocusLifecyclePhase.paused: {
      FocusLifecyclePhase.resuming,
      FocusLifecyclePhase.completing,
      FocusLifecyclePhase.cancelling,
    },
    FocusLifecyclePhase.resuming: {
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.paused,
      FocusLifecyclePhase.permissionRequired,
      FocusLifecyclePhase.restrictionUnavailable,
      FocusLifecyclePhase.restrictionFailed,
    },
    FocusLifecyclePhase.completing: {
      FocusLifecyclePhase.completed,
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.paused,
    },
    FocusLifecyclePhase.cancelling: {
      FocusLifecyclePhase.cancelled,
      FocusLifecyclePhase.active,
      FocusLifecyclePhase.paused,
    },
    FocusLifecyclePhase.completed: {
      FocusLifecyclePhase.preparing,
      FocusLifecyclePhase.recovering,
      FocusLifecyclePhase.idle,
    },
    FocusLifecyclePhase.cancelled: {
      FocusLifecyclePhase.preparing,
      FocusLifecyclePhase.recovering,
      FocusLifecyclePhase.idle,
    },
  };

  static bool canTransition(
      FocusLifecyclePhase from, FocusLifecyclePhase to) {
    if (from == to) return true;
    return _allowed[from]?.contains(to) ?? false;
  }
}

enum PlatformCapabilityStatus {
  supported,
  supportedWithLimitations,
  permissionRequired,
  requiresEntitlement,
  unsupported,
}

enum RestrictionEnforcementStatus {
  inactive,
  active,
  paused,
  permissionDenied,
  requiresEntitlement,
  unsupported,
  error,
}

class FocusPlatformCapabilities {
  final PlatformCapabilityStatus status;
  final bool canDiscoverApps;
  final bool canBlockApps;
  final bool hasUsageAccessPermission;
  final bool hasOverlayPermission;
  final String explanation;
  final List<String> requiredPermissions;

  const FocusPlatformCapabilities({
    required this.status,
    required this.canDiscoverApps,
    required this.canBlockApps,
    this.hasUsageAccessPermission = false,
    this.hasOverlayPermission = false,
    required this.explanation,
    this.requiredPermissions = const [],
  });

  bool get isReadyToEnforce =>
      (status == PlatformCapabilityStatus.supported ||
          status == PlatformCapabilityStatus.supportedWithLimitations) &&
      canBlockApps;
}

class RestrictionActivationResult {
  final RestrictionEnforcementStatus status;
  final bool isEnforced;
  final String message;

  const RestrictionActivationResult({
    required this.status,
    required this.isEnforced,
    required this.message,
  });
}

class ActiveRestrictionState {
  final String sessionId;
  final String profileId;
  final String profileName;
  final String studyMode;
  final bool strictMode;
  final List<String> blockedAppIds;
  final List<String> allowedAppIds;
  final RestrictionEnforcementStatus enforcementStatus;
  final DateTime startedAt;
  final int targetDurationMinutes;
  final String statusMessage;

  const ActiveRestrictionState({
    required this.sessionId,
    required this.profileId,
    required this.profileName,
    required this.studyMode,
    required this.strictMode,
    required this.blockedAppIds,
    required this.allowedAppIds,
    required this.enforcementStatus,
    required this.startedAt,
    required this.targetDurationMinutes,
    required this.statusMessage,
  });

  ActiveRestrictionState copyWith({
    RestrictionEnforcementStatus? enforcementStatus,
    String? statusMessage,
  }) {
    return ActiveRestrictionState(
      sessionId: sessionId,
      profileId: profileId,
      profileName: profileName,
      studyMode: studyMode,
      strictMode: strictMode,
      blockedAppIds: blockedAppIds,
      allowedAppIds: allowedAppIds,
      enforcementStatus: enforcementStatus ?? this.enforcementStatus,
      startedAt: startedAt,
      targetDurationMinutes: targetDurationMinutes,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'sessionId': sessionId,
      'profileId': profileId,
      'profileName': profileName,
      'studyMode': studyMode,
      'strictMode': strictMode,
      'blockedAppIds': blockedAppIds,
      'allowedAppIds': allowedAppIds,
      'enforcementStatus': enforcementStatus.name,
      'startedAt': startedAt.toUtc().toIso8601String(),
      'targetDurationMinutes': targetDurationMinutes,
      'statusMessage': statusMessage,
    };
  }

  factory ActiveRestrictionState.fromJson(Map<String, dynamic> json) {
    final statusName = json['enforcementStatus']?.toString() ?? 'inactive';
    final status = RestrictionEnforcementStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => RestrictionEnforcementStatus.inactive,
    );
    return ActiveRestrictionState(
      sessionId: json['sessionId']?.toString() ?? '',
      profileId: json['profileId']?.toString() ?? '',
      profileName: json['profileName']?.toString() ?? 'Focus Session',
      studyMode: json['studyMode']?.toString() ?? 'DeepFocus',
      strictMode: json['strictMode'] as bool? ?? false,
      blockedAppIds: (json['blockedAppIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      allowedAppIds: (json['allowedAppIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      enforcementStatus: status,
      startedAt: json['startedAt'] != null
          ? DateTime.tryParse(json['startedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      targetDurationMinutes:
          (json['targetDurationMinutes'] as num?)?.toInt() ?? 45,
      statusMessage: json['statusMessage']?.toString() ?? '',
    );
  }
}
