import 'package:camera/camera.dart';
import '../../domain/entities/presence_state.dart';
import '../../domain/repositories/presence_detection_repository.dart';

class WebPresenceRepository implements PresenceDetectionRepository {
  @override
  bool get isSupportedOnPlatform => false;

  @override
  Future<void> initialize(PresenceConfig config) async {}

  @override
  Future<PresenceDetectionResult> processCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  }) async {
    return PresenceDetectionResult(
      faceDetected: false,
      faceCount: 0,
      timestamp: DateTime.now(),
      errorMessage:
          'On-device camera frame streaming is unavailable on Flutter Web.',
    );
  }

  @override
  Future<void> dispose() async {}
}
