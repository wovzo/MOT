import '../entities/focus_restriction_state.dart';
import '../entities/installed_app_info.dart';

abstract class AppRestrictionService {
  Future<FocusPlatformCapabilities> getPlatformCapabilities();

  Future<List<InstalledAppInfo>> getInstalledApps();

  Future<bool> requestRequiredPermissions();

  Future<void> openPlatformPermissionSettings();

  Future<RestrictionActivationResult> startRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  });

  Future<RestrictionActivationResult> pauseRestrictions({
    required String sessionId,
  });

  Future<RestrictionActivationResult> resumeRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  });

  Future<void> stopRestrictions({String? sessionId});

  Future<RestrictionActivationResult> getRestrictionStatus();

  Future<bool> recoverStaleState();
}
