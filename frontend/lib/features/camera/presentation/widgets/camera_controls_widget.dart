import 'package:flutter/material.dart';
import '../../domain/entities/camera_state.dart';

class CameraControlsWidget extends StatelessWidget {
  final FocusCameraState cameraState;
  final VoidCallback onToggleCamera;
  final VoidCallback onSwitchCamera;

  const CameraControlsWidget({
    super.key,
    required this.cameraState,
    required this.onToggleCamera,
    required this.onSwitchCamera,
  });

  @override
  Widget build(BuildContext context) {
    final isOn = cameraState.isEnabled;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('focusCameraToggleButton'),
            onPressed: onToggleCamera,
            icon: Icon(
              isOn ? Icons.videocam : Icons.videocam_off_outlined,
              color: isOn ? const Color(0xFF00D9C0) : Colors.white70,
              size: 18,
            ),
            label: Text(
              isOn ? 'Camera ON' : 'Camera OFF',
              style: TextStyle(
                color: isOn ? const Color(0xFF00D9C0) : Colors.white70,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: isOn ? const Color(0xFF00D9C0) : Colors.white24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        if (cameraState.canSwitchCamera && isOn) ...[
          const SizedBox(width: 8),
          IconButton(
            key: const Key('focusCameraSwitchButton'),
            onPressed: onSwitchCamera,
            tooltip: 'Switch Front/Rear Camera',
            icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white),
          ),
        ],
      ],
    );
  }
}
