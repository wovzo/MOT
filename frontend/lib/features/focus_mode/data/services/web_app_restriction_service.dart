import '../../domain/entities/focus_restriction_state.dart';
import '../../domain/entities/installed_app_info.dart';
import '../../domain/repositories/app_restriction_service.dart';

class WebAppRestrictionService implements AppRestrictionService {
  static const String _webExplanation =
      'External application blocking is not supported in web browsers. '
      'MOT will run your focus timer in a distraction-free workspace without restricting other OS applications.';

  @override
  Future<FocusPlatformCapabilities> getPlatformCapabilities() async {
    return const FocusPlatformCapabilities(
      status: PlatformCapabilityStatus.unsupported,
      canDiscoverApps: false,
      canBlockApps: false,
      explanation: _webExplanation,
    );
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() async {
    return const [];
  }

  @override
  Future<bool> requestRequiredPermissions() async => false;

  @override
  Future<void> openPlatformPermissionSettings() async {}

  @override
  Future<RestrictionActivationResult> startRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  }) async {
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.unsupported,
      isEnforced: false,
      message: _webExplanation,
    );
  }

  @override
  Future<RestrictionActivationResult> pauseRestrictions({
    required String sessionId,
  }) async {
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.inactive,
      isEnforced: false,
      message: 'Session paused. No external restrictions active on Web.',
    );
  }

  @override
  Future<RestrictionActivationResult> resumeRestrictions({
    required String sessionId,
    required List<String> blockedAppIds,
    required List<String> allowedAppIds,
    required bool strictMode,
  }) async {
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.unsupported,
      isEnforced: false,
      message: _webExplanation,
    );
  }

  @override
  Future<void> stopRestrictions({String? sessionId}) async {}

  @override
  Future<RestrictionActivationResult> getRestrictionStatus() async {
    return const RestrictionActivationResult(
      status: RestrictionEnforcementStatus.unsupported,
      isEnforced: false,
      message: _webExplanation,
    );
  }

  @override
  Future<bool> recoverStaleState() async => true;
}
