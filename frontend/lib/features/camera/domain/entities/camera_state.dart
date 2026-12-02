import 'package:camera/camera.dart';

enum FocusCameraStatus {
  disabled,
  requestingPermission,
  initializing,
  active,
  pausedByLifecycle,
  permissionDenied,
  permissionPermanentlyDenied,
  unavailable,
  error,
}

enum CameraPermissionStatus {
  unknown,
  granted,
  denied,
  permanentlyDenied,
  unsupported,
}

enum CameraLensOption {
  front,
  back,
  external,
}

class FocusCameraState {
  final FocusCameraStatus status;
  final CameraPermissionStatus permissionStatus;
  final CameraLensOption activeLens;
  final bool canSwitchCamera;
  final bool isExpanded;
  final bool wasEnabledInSession;
  final int accumulatedCameraSeconds;
  final DateTime? enabledAt;
  final String? errorMessage;
  final CameraController? controller;

  const FocusCameraState({
    this.status = FocusCameraStatus.disabled,
    this.permissionStatus = CameraPermissionStatus.unknown,
    this.activeLens = CameraLensOption.front,
    this.canSwitchCamera = false,
    this.isExpanded = false,
    this.wasEnabledInSession = false,
    this.accumulatedCameraSeconds = 0,
    this.enabledAt,
    this.errorMessage,
    this.controller,
  });

  bool get isEnabled =>
      status == FocusCameraStatus.active ||
      status == FocusCameraStatus.initializing ||
      status == FocusCameraStatus.requestingPermission;

  bool get isPreviewReady =>
      status == FocusCameraStatus.active && controller != null;

  int computeTotalCameraSeconds({DateTime? now}) {
    if (status == FocusCameraStatus.active && enabledAt != null) {
      final delta = (now ?? DateTime.now()).difference(enabledAt!).inSeconds;
      return accumulatedCameraSeconds + (delta > 0 ? delta : 0);
    }
    return accumulatedCameraSeconds;
  }

  FocusCameraState copyWith({
    FocusCameraStatus? status,
    CameraPermissionStatus? permissionStatus,
    CameraLensOption? activeLens,
    bool? canSwitchCamera,
    bool? isExpanded,
    bool? wasEnabledInSession,
    int? accumulatedCameraSeconds,
    DateTime? enabledAt,
    bool clearEnabledAt = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    CameraController? controller,
    bool clearController = false,
  }) {
    return FocusCameraState(
      status: status ?? this.status,
      permissionStatus: permissionStatus ?? this.permissionStatus,
      activeLens: activeLens ?? this.activeLens,
      canSwitchCamera: canSwitchCamera ?? this.canSwitchCamera,
      isExpanded: isExpanded ?? this.isExpanded,
      wasEnabledInSession: wasEnabledInSession ?? this.wasEnabledInSession,
      accumulatedCameraSeconds:
          accumulatedCameraSeconds ?? this.accumulatedCameraSeconds,
      enabledAt: clearEnabledAt ? null : (enabledAt ?? this.enabledAt),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      controller: clearController ? null : (controller ?? this.controller),
    );
  }
}
