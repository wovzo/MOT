import 'package:camera/camera.dart';
import '../entities/camera_state.dart';

class CameraInitResult {
  final CameraController controller;
  final CameraLensOption activeLens;
  final bool canSwitchCamera;

  const CameraInitResult({
    required this.controller,
    required this.activeLens,
    required this.canSwitchCamera,
  });
}

class CameraFailureException implements Exception {
  final CameraPermissionStatus? permissionStatus;
  final bool isUnavailable;
  final String message;

  CameraFailureException(
    this.message, {
    this.permissionStatus,
    this.isUnavailable = false,
  });

  @override
  String toString() => message;
}

abstract class CameraRepository {
  Future<CameraPermissionStatus> checkAndRequestPermission();
  Future<bool> openSystemSettings();
  Future<CameraInitResult> initializeCamera({
    required CameraLensOption preferredLens,
  });
  Future<void> disposeController(CameraController? controller);
}
