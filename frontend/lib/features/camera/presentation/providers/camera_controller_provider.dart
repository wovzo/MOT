import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/device_camera_repository.dart';
import '../../domain/entities/camera_state.dart';
import '../../domain/repositories/camera_repository.dart';

final cameraRepositoryProvider = Provider<CameraRepository>((ref) {
  return DeviceCameraRepository();
});

final focusCameraProvider =
    StateNotifierProvider<FocusCameraNotifier, FocusCameraState>((ref) {
  final repo = ref.watch(cameraRepositoryProvider);
  return FocusCameraNotifier(repo);
});

class FocusCameraNotifier extends StateNotifier<FocusCameraState> {
  final CameraRepository _repository;
  bool _isBusy = false;

  FocusCameraNotifier(this._repository) : super(const FocusCameraState());

  Future<void> enableCamera({CameraLensOption? lens}) async {
    if (_isBusy || state.status == FocusCameraStatus.active) return;
    _isBusy = true;

    final targetLens = lens ?? state.activeLens;
    state = state.copyWith(
      status: FocusCameraStatus.requestingPermission,
      clearErrorMessage: true,
    );

    try {
      final permission = await _repository.checkAndRequestPermission();
      if (!mounted) return;

      if (permission == CameraPermissionStatus.denied) {
        state = state.copyWith(
          status: FocusCameraStatus.permissionDenied,
          permissionStatus: permission,
          errorMessage:
              'Camera permission denied. Your study timer continues normally.',
        );
        return;
      }
      if (permission == CameraPermissionStatus.permanentlyDenied) {
        state = state.copyWith(
          status: FocusCameraStatus.permissionPermanentlyDenied,
          permissionStatus: permission,
          errorMessage:
              'Camera permission is permanently denied. Open system settings to allow access.',
        );
        return;
      }
      if (permission == CameraPermissionStatus.unsupported) {
        state = state.copyWith(
          status: FocusCameraStatus.unavailable,
          permissionStatus: permission,
          errorMessage:
              'Browser camera requires HTTPS or localhost.',
        );
        return;
      }

      state = state.copyWith(
        status: FocusCameraStatus.initializing,
        permissionStatus: CameraPermissionStatus.granted,
      );

      // Dispose any stale controller before initializing a new one
      await _repository.disposeController(state.controller);

      final result = await _repository.initializeCamera(preferredLens: targetLens);
      if (!mounted) {
        await _repository.disposeController(result.controller);
        return;
      }

      state = state.copyWith(
        status: FocusCameraStatus.active,
        permissionStatus: CameraPermissionStatus.granted,
        activeLens: result.activeLens,
        canSwitchCamera: result.canSwitchCamera,
        wasEnabledInSession: true,
        enabledAt: DateTime.now(),
        controller: result.controller,
        clearErrorMessage: true,
      );
    } on CameraFailureException catch (e) {
      if (!mounted) return;
      if (e.permissionStatus == CameraPermissionStatus.denied) {
        state = state.copyWith(
          status: FocusCameraStatus.permissionDenied,
          permissionStatus: CameraPermissionStatus.denied,
          errorMessage: e.message,
          clearController: true,
          clearEnabledAt: true,
        );
      } else if (e.isUnavailable) {
        state = state.copyWith(
          status: FocusCameraStatus.unavailable,
          errorMessage: e.message,
          clearController: true,
          clearEnabledAt: true,
        );
      } else {
        state = state.copyWith(
          status: FocusCameraStatus.error,
          errorMessage: e.message,
          clearController: true,
          clearEnabledAt: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        status: FocusCameraStatus.error,
        errorMessage: 'Unexpected camera error: $e',
        clearController: true,
        clearEnabledAt: true,
      );
    } finally {
      _isBusy = false;
    }
  }

  Future<void> disableCamera({
    FocusCameraStatus targetStatus = FocusCameraStatus.disabled,
  }) async {
    final totalSecs = state.computeTotalCameraSeconds();
    final oldController = state.controller;

    state = state.copyWith(
      status: targetStatus,
      accumulatedCameraSeconds: totalSecs,
      clearEnabledAt: true,
      clearController: true,
    );

    await _repository.disposeController(oldController);
  }

  Future<void> toggleCamera() async {
    if (state.isEnabled) {
      await disableCamera();
    } else {
      await enableCamera();
    }
  }

  Future<void> switchCamera() async {
    if (_isBusy || !state.canSwitchCamera) return;
    final nextLens = state.activeLens == CameraLensOption.front
        ? CameraLensOption.back
        : CameraLensOption.front;

    if (state.status == FocusCameraStatus.active) {
      await disableCamera();
    }
    await enableCamera(lens: nextLens);
  }

  void toggleExpanded() {
    state = state.copyWith(isExpanded: !state.isExpanded);
  }

  Future<void> openSettings() async {
    await _repository.openSystemSettings();
  }

  /// Releases hardware camera on background/lock; never auto-restarts on resume
  /// if permission was revoked or an error occurred.
  Future<void> handleAppLifecycleState(AppLifecycleState appState) async {
    if (appState == AppLifecycleState.inactive ||
        appState == AppLifecycleState.paused ||
        appState == AppLifecycleState.hidden) {
      if (state.status == FocusCameraStatus.active ||
          state.status == FocusCameraStatus.initializing) {
        await disableCamera(targetStatus: FocusCameraStatus.pausedByLifecycle);
      }
    }
  }

  void resetSessionMetadata() {
    state = state.copyWith(
      wasEnabledInSession: state.status == FocusCameraStatus.active,
      accumulatedCameraSeconds: 0,
      enabledAt: state.status == FocusCameraStatus.active ? DateTime.now() : null,
      clearEnabledAt: state.status != FocusCameraStatus.active,
    );
  }

  @override
  void dispose() {
    unawaited(_repository.disposeController(state.controller));
    super.dispose();
  }
}
