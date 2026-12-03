import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../domain/entities/focus_restriction_state.dart';
import '../../domain/entities/installed_app_info.dart';
import '../../domain/repositories/app_restriction_service.dart';

class MethodChannelAppRestrictionService implements AppRestrictionService {
  static const MethodChannel _channel =
      MethodChannel('com.wovzo.mind_on_track/focus_restrictions');

  TargetPlatform get _platform => defaultTargetPlatform;

  @override
  Future<FocusPlatformCapabilities> getPlatformCapabilities() async {
    try {
      final result =
          await _channel.invokeMapMethod<String, dynamic>('getCapabilities');
      if (result == null) {
        return _defaultUnavailableCapabilities();
      }
      final statusStr = result['status']?.toString() ?? 'unsupported';
      final status = PlatformCapabilityStatus.values.firstWhere(
        (s) => s.name == statusStr,
        orElse: () => PlatformCapabilityStatus.unsupported,
      );
      return FocusPlatformCapabilities(
        status: status,
        canDiscoverApps: result['canDiscoverApps'] as bool? ?? false,
        canBlockApps: result['canBlockApps'] as bool? ?? false,
        hasUsageAccessPermission:
            result['hasUsageAccessPermission'] as bool? ?? false,
        hasOverlayPermission:
            result['hasOverlayPermission'] as bool? ?? false,
        explanation: result['explanation']?.toString() ??
            'Platform capability status reported by native host.',
        requiredPermissions: (result['requiredPermissions'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );
    } on MissingPluginException {
      return _defaultUnavailableCapabilities();
    } on PlatformException catch (e) {
      return FocusPlatformCapabilities(
        status: PlatformCapabilityStatus.unsupported,
        canDiscoverApps: false,
        canBlockApps: false,
        explanation: e.message ?? 'Native restriction check failed.',
      );
    }
  }

  FocusPlatformCapabilities _defaultUnavailableCapabilities() {
    if (_platform == TargetPlatform.iOS) {
      return const FocusPlatformCapabilities(
        status: PlatformCapabilityStatus.requiresEntitlement,
        canDiscoverApps: false,
        canBlockApps: false,
        explanation:
            'iOS Screen Time blocking requires Apple FamilyControls entitlement approval (com.apple.developer.family-controls) and iOS 16+ authorization.',
        requiredPermissions: ['FamilyControls Entitlement'],
      );
    }
    if (_platform == TargetPlatform.android) {
      return const FocusPlatformCapabilities(
        status: PlatformCapabilityStatus.unsupported,
        canDiscoverApps: false,
        canBlockApps: false,
        explanation:
            'Android native restriction bridge is not enabled on this build yet (planned for Phase 8C after device PoC). Study timer will run without app blocking.',
        requiredPermissions: [
          'Usage Access (PACKAGE_USAGE_STATS)',
          'Display over other apps (SYSTEM_ALERT_WINDOW)',
        ],
      );
    }
    return const FocusPlatformCapabilities(
      status: PlatformCapabilityStatus.unsupported,
      canDiscoverApps: false,
      canBlockApps: false,
      explanation:
          'Application blocking is not supported on this desktop platform. MOT will run your focus timer without restricting other apps.',
    );
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final rawList =
          await _channel.invokeListMethod<dynamic>('getInstalledApps');
      if (rawList == null) return const [];
      return rawList
          .whereType<Map<dynamic, dynamic>>()
          .map(InstalledAppInfo.fromMap)
          .where((app) => !app.isEssential)
          .toList()
        ..sort((a, b) =>
            a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<bool> requestRequiredPermissions() async {
    try {
      final granted =
          await _channel.invokeMethod<bool>('requestPermissions');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> openPlatformPermissionSettings() async {
    try {
      await _channel.invokeMethod<void>('openPermissionSettings');
    } on MissingPluginException {
      // No-op when native channel is not present on current build.
    } on PlatformException {
      // No-op.
    }
  }

  @override
  Future<RestrictionActivationResult> startRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  }) async {
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('startRestrictions', {
        'sessionId': sessionId,
        'blockedAppIds': blockedAppIds,
        'allowedAppIds': allowedAppIds,
        'strictMode': strictMode,
      });
      return _parseActivationResult(res);
    } on MissingPluginException {
      final cap = _defaultUnavailableCapabilities();
      return RestrictionActivationResult(
        status: cap.status == PlatformCapabilityStatus.requiresEntitlement
            ? RestrictionEnforcementStatus.requiresEntitlement
            : RestrictionEnforcementStatus.unsupported,
        isEnforced: false,
        message: cap.explanation,
      );
    } on PlatformException catch (e) {
      return RestrictionActivationResult(
        status: RestrictionEnforcementStatus.error,
        isEnforced: false,
        message: e.message ?? 'Failed to activate platform restrictions.',
      );
    }
  }

  @override
  Future<RestrictionActivationResult> pauseRestrictions({
    required String sessionId,
  }) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
          'pauseRestrictions', {'sessionId': sessionId});
      if (res != null) return _parseActivationResult(res);
    } on MissingPluginException {
      // Fall through to inactive.
    } on PlatformException {
      // Fall through.
    }
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.inactive,
      isEnforced: false,
      message: 'Session paused; restrictions released.',
    );
  }

  @override
  Future<RestrictionActivationResult> resumeRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  }) async {
    try {
      final res = await _channel
          .invokeMapMethod<String, dynamic>('resumeRestrictions', {
        'sessionId': sessionId,
        'blockedAppIds': blockedAppIds,
        'allowedAppIds': allowedAppIds,
        'strictMode': strictMode,
      });
      return _parseActivationResult(res);
    } on MissingPluginException {
      final cap = _defaultUnavailableCapabilities();
      return RestrictionActivationResult(
        status: cap.status == PlatformCapabilityStatus.requiresEntitlement
            ? RestrictionEnforcementStatus.requiresEntitlement
            : RestrictionEnforcementStatus.unsupported,
        isEnforced: false,
        message: cap.explanation,
      );
    } on PlatformException catch (e) {
      return RestrictionActivationResult(
        status: RestrictionEnforcementStatus.error,
        isEnforced: false,
        message: e.message ?? 'Failed to resume platform restrictions.',
      );
    }
  }

  @override
  Future<void> stopRestrictions({String? sessionId}) async {
    try {
      await _channel.invokeMethod<void>('stopRestrictions', {
        if (sessionId != null) 'sessionId': sessionId,
      });
    } on MissingPluginException {
      // Safe no-op when native host does not implement restriction bridge.
    } on PlatformException {
      // Best-effort release.
    }
  }

  @override
  Future<RestrictionActivationResult> getRestrictionStatus() async {
    try {
      final res =
          await _channel.invokeMapMethod<String, dynamic>('getStatus');
      return _parseActivationResult(res);
    } on MissingPluginException {
      final cap = _defaultUnavailableCapabilities();
      return RestrictionActivationResult(
        status: cap.status == PlatformCapabilityStatus.requiresEntitlement
            ? RestrictionEnforcementStatus.requiresEntitlement
            : RestrictionEnforcementStatus.unsupported,
        isEnforced: false,
        message: cap.explanation,
      );
    } on PlatformException catch (e) {
      return RestrictionActivationResult(
        status: RestrictionEnforcementStatus.error,
        isEnforced: false,
        message: e.message ?? 'Failed to query native restriction status.',
      );
    }
  }

  @override
  Future<bool> recoverStaleState() async {
    try {
      final res = await _channel.invokeMethod<bool>('recoverStaleState');
      return res ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  RestrictionActivationResult _parseActivationResult(
      Map<String, dynamic>? res) {
    if (res == null) {
      return const RestrictionActivationResult(
        status: RestrictionEnforcementStatus.unsupported,
        isEnforced: false,
        message: 'Native host did not confirm restriction activation.',
      );
    }
    final statusStr = res['status']?.toString() ?? 'unsupported';
    final status = RestrictionEnforcementStatus.values.firstWhere(
      (s) => s.name == statusStr,
      orElse: () => RestrictionEnforcementStatus.unsupported,
    );
    final isEnforced = (res['isEnforced'] as bool? ?? false) &&
        status == RestrictionEnforcementStatus.active;
    return RestrictionActivationResult(
      status: status,
      isEnforced: isEnforced,
      message: res['message']?.toString() ??
          (isEnforced
              ? 'Restrictions active.'
              : 'Restrictions not active on this device.'),
    );
  }
}
