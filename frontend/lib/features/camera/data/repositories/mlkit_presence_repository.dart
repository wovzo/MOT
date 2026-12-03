import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../../domain/entities/presence_state.dart';
import '../../domain/repositories/presence_detection_repository.dart';

class MlKitPresenceRepository implements PresenceDetectionRepository {
  FaceDetector? _detector;

  @override
  bool get isSupportedOnPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialize(PresenceConfig config) async {
    if (!isSupportedOnPlatform) return;
    await _detector?.close();
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.fast,
        enableClassification: false,
        enableContours: false,
        enableLandmarks: false,
        enableTracking: false,
      ),
    );
  }

  @override
  Future<PresenceDetectionResult> processCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) async {
    final now = DateTime.now();
    if (!isSupportedOnPlatform || _detector == null) {
      return PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: now,
        errorMessage: 'On-device ML Kit detector is not initialized.',
      );
    }

    try {
      final inputImage = _toInputImage(
        image,
        sensorOrientation: sensorOrientation,
      );
      if (inputImage == null) {
        return PresenceDetectionResult(
          faceDetected: false,
          faceCount: 0,
          timestamp: now,
          errorMessage: 'Unsupported camera frame format.',
        );
      }

      final faces = await _detector!.processImage(inputImage);
      return PresenceDetectionResult(
        faceDetected: faces.isNotEmpty,
        faceCount: faces.length,
        timestamp: now,
      );
    } catch (_) {
      return PresenceDetectionResult(
        faceDetected: false,
        faceCount: 0,
        timestamp: now,
        errorMessage: 'Unable to process camera frame for presence detection.',
      );
    }
  }

  InputImage? _toInputImage(
    CameraImage image, {
    required int sensorOrientation,
  }) {
    final rotation =
        InputImageRotationValue.fromRawValue(sensorOrientation) ??
            InputImageRotation.rotation0deg;
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null || image.planes.isEmpty) return null;

    final Uint8List bytes;
    if (image.planes.length == 1) {
      bytes = image.planes.first.bytes;
    } else {
      final allBytes = WriteBuffer();
      for (final plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      bytes = allBytes.done().buffer.asUint8List();
    }

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    final detector = _detector;
    _detector = null;
    if (detector != null) {
      await detector.close();
    }
  }
}
