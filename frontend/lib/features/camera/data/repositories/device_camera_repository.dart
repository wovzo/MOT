import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/camera_state.dart';
import '../../domain/repositories/camera_repository.dart';

class DeviceCameraRepository implements CameraRepository {
  @override
  Future<CameraPermissionStatus> checkAndRequestPermission() async {
    if (kIsWeb) {
      // Check secure context requirement on Web (HTTPS or localhost)
      final uri = Uri.base;
      final isSecureContext = uri.scheme == 'https' ||
          uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host.isEmpty;
      if (!isSecureContext) {
        return CameraPermissionStatus.unsupported;
      }
      // Browser getUserMedia permission prompt is triggered during camera initialization
      return CameraPermissionStatus.granted;
    }

    try {
      final status = await Permission.camera.status;
      if (status.isGranted || status.isLimited) {
        return CameraPermissionStatus.granted;
      }
      if (status.isPermanentlyDenied || status.isRestricted) {
        return CameraPermissionStatus.permanentlyDenied;
      }

      final requested = await Permission.camera.request();
      if (requested.isGranted || requested.isLimited) {
        return CameraPermissionStatus.granted;
      }
      if (requested.isPermanentlyDenied || requested.isRestricted) {
        return CameraPermissionStatus.permanentlyDenied;
      }
      return CameraPermissionStatus.denied;
    } catch (_) {
      return CameraPermissionStatus.unsupported;
    }
  }

  @override
  Future<bool> openSystemSettings() async {
    if (kIsWeb) return false;
    return openAppSettings();
  }

  @override
  Future<CameraInitResult> initializeCamera({
    required CameraLensOption preferredLens,
  }) async {
    List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException catch (e) {
      throw _mapCameraException(e);
    } catch (e) {
      throw CameraFailureException('Unable to access device cameras: $e');
    }

    if (cameras.isEmpty) {
      throw CameraFailureException(
        'No camera detected on this device.',
        isUnavailable: true,
      );
    }

    final targetDirection = switch (preferredLens) {
      CameraLensOption.front => CameraLensDirection.front,
      CameraLensOption.back => CameraLensDirection.back,
      CameraLensOption.external => CameraLensDirection.external,
    };

    final selected = cameras.firstWhere(
      (c) => c.lensDirection == targetDirection,
      orElse: () => cameras.first,
    );

    final actualLens = switch (selected.lensDirection) {
      CameraLensDirection.front => CameraLensOption.front,
      CameraLensDirection.back => CameraLensOption.back,
      CameraLensDirection.external => CameraLensOption.external,
    };

    final hasFront =
        cameras.any((c) => c.lensDirection == CameraLensDirection.front);
    final hasBack =
        cameras.any((c) => c.lensDirection == CameraLensDirection.back);
    final canSwitch = (hasFront && hasBack) || cameras.length > 1;

    // Phase 4A/9E: Personal camera only — never request microphone/audio permission.
    // Use NV21 on Android and BGRA8888 on iOS so ML Kit InputImage.fromBytes
    // receives a supported single-plane buffer without format conversion errors.
    final ImageFormatGroup? imageFormatGroup = kIsWeb
        ? null
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => ImageFormatGroup.nv21,
            TargetPlatform.iOS => ImageFormatGroup.bgra8888,
            _ => null,
          };

    final controller = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: imageFormatGroup,
    );

    try {
      await controller.initialize();
      return CameraInitResult(
        controller: controller,
        activeLens: actualLens,
        canSwitchCamera: canSwitch,
      );
    } on CameraException catch (e) {
      await disposeController(controller);
      throw _mapCameraException(e);
    } catch (e) {
      await disposeController(controller);
      throw CameraFailureException('Failed to initialize camera preview: $e');
    }
  }

  CameraFailureException _mapCameraException(CameraException e) {
    final code = e.code.toLowerCase();
    final desc = (e.description ?? '').toLowerCase();
    if (code.contains('permission') ||
        code.contains('denied') ||
        code.contains('notallowed') ||
        desc.contains('permission') ||
        desc.contains('denied')) {
      return CameraFailureException(
        'Camera permission was denied. Enable camera access to use focus preview.',
        permissionStatus: CameraPermissionStatus.denied,
      );
    }
    if (code.contains('notfound') ||
        desc.contains('no camera') ||
        desc.contains('not found')) {
      return CameraFailureException(
        'No camera hardware was found.',
        isUnavailable: true,
      );
    }
    if (code.contains('inuse') || desc.contains('in use')) {
      return CameraFailureException(
        'Camera is currently in use by another application.',
      );
    }
    return CameraFailureException(
      e.description ?? 'Camera error (${e.code}).',
    );
  }

  @override
  Future<void> disposeController(CameraController? controller) async {
    if (controller == null) return;
    try {
      await controller.dispose();
    } catch (_) {}
  }
}
