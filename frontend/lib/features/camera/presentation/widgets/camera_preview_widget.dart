import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../domain/entities/camera_state.dart';

class CameraPreviewWidget extends StatelessWidget {
  final FocusCameraState cameraState;
  final VoidCallback onToggleExpand;
  final VoidCallback onEnableCamera;
  final VoidCallback onOpenSettings;
  final Widget? previewOverride;

  const CameraPreviewWidget({
    super.key,
    required this.cameraState,
    required this.onToggleExpand,
    required this.onEnableCamera,
    required this.onOpenSettings,
    this.previewOverride,
  });

  @override
  Widget build(BuildContext context) {
    final height = cameraState.isExpanded ? 260.0 : 140.0;

    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF181533),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: cameraState.isPreviewReady
              ? const Color(0xFF00D9C0).withValues(alpha: 0.6)
              : Colors.white12,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (cameraState.status) {
      case FocusCameraStatus.disabled:
        return _statusPlaceholder(
          icon: Icons.videocam_off_outlined,
          iconColor: Colors.white38,
          title: 'Personal Focus Camera is OFF',
          subtitle:
              'Optional local preview. Video is never recorded or shared.',
        );
      case FocusCameraStatus.pausedByLifecycle:
        return _statusPlaceholder(
          icon: Icons.pause_circle_outline,
          iconColor: Colors.amber,
          title: 'Camera paused in background',
          subtitle: 'Tap Resume Camera when ready.',
          actionLabel: 'Resume Camera',
          onAction: onEnableCamera,
        );
      case FocusCameraStatus.requestingPermission:
      case FocusCameraStatus.initializing:
        return const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xFF00D9C0)),
              SizedBox(height: 10),
              Text(
                'Starting camera preview...',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        );
      case FocusCameraStatus.permissionDenied:
        return _statusPlaceholder(
          icon: Icons.no_photography_outlined,
          iconColor: Colors.amber,
          title: 'Camera permission denied',
          subtitle: cameraState.errorMessage ??
              'Your study timer continues normally without camera.',
          actionLabel: 'Allow Camera',
          onAction: onEnableCamera,
        );
      case FocusCameraStatus.permissionPermanentlyDenied:
        return _statusPlaceholder(
          icon: Icons.settings_outlined,
          iconColor: Colors.orangeAccent,
          title: 'Camera access blocked in settings',
          subtitle: cameraState.errorMessage ??
              'Enable camera permission in system settings.',
          actionLabel: 'Open Settings',
          onAction: onOpenSettings,
        );
      case FocusCameraStatus.unavailable:
      case FocusCameraStatus.error:
        return _statusPlaceholder(
          icon: Icons.error_outline,
          iconColor: Colors.redAccent,
          title: 'Camera unavailable',
          subtitle: cameraState.errorMessage ??
              'Timer continues normally without camera.',
          actionLabel: 'Retry',
          onAction: onEnableCamera,
        );
      case FocusCameraStatus.active:
        final controller = cameraState.controller;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (previewOverride != null)
              previewOverride!
            else if (controller != null && controller.value.isInitialized)
              FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.previewSize?.height ?? 320,
                  height: controller.value.previewSize?.width ?? 240,
                  child: CameraPreview(controller),
                ),
              )
            else
              const Center(
                child: CircularProgressIndicator(color: Color(0xFF00D9C0)),
              ),
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fiber_manual_record,
                        color: Color(0xFF00D9C0), size: 10),
                    SizedBox(width: 4),
                    Text(
                      'LOCAL PREVIEW',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                key: const Key('cameraExpandToggle'),
                onPressed: onToggleExpand,
                icon: Icon(
                  cameraState.isExpanded
                      ? Icons.fullscreen_exit
                      : Icons.fullscreen,
                  color: Colors.white,
                ),
                tooltip:
                    cameraState.isExpanded ? 'Collapse preview' : 'Expand preview',
              ),
            ),
          ],
        );
    }
  }

  Widget _statusPlaceholder({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                    color: Color(0xFF00D9C0),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
