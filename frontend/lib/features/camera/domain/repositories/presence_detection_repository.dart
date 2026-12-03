import 'package:camera/camera.dart';
import '../entities/presence_state.dart';

abstract class PresenceDetectionRepository {
  bool get isSupportedOnPlatform;

  Future<void> initialize(PresenceConfig config);

  Future<PresenceDetectionResult> processCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required CameraLensDirection lensDirection,
  });

  Future<void> dispose();
}
