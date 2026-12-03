import 'package:flutter/material.dart';

class PrivacyExplanationDialog extends StatelessWidget {
  final bool isReviewMode;

  const PrivacyExplanationDialog({
    super.key,
    this.isReviewMode = false,
  });

  static Future<bool?> show(
    BuildContext context, {
    bool isReviewMode = false,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: isReviewMode,
      builder: (ctx) => PrivacyExplanationDialog(isReviewMode: isReviewMode),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('privacyExplanationDialog'),
      backgroundColor: const Color(0xFF1E1B3A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
      ),
      title: const Row(
        children: [
          Icon(Icons.privacy_tip_outlined, color: Color(0xFF00D9C0), size: 22),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Verified Focus & Privacy',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Verified Focus estimates whether a face is visible in your camera frame during a study session.',
                style: TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 12),
              const _PrivacyPoint(
                icon: Icons.tune_outlined,
                text: 'Camera access is optional. The normal study timer works without camera access.',
              ),
              const _PrivacyPoint(
                icon: Icons.smartphone_outlined,
                text: 'Face visibility is estimated locally on your device. Camera frames are never uploaded, saved, or recorded.',
              ),
              const _PrivacyPoint(
                icon: Icons.face_retouching_off_outlined,
                text: 'No facial recognition, biometric storage, or identity matching is performed.',
              ),
              const _PrivacyPoint(
                icon: Icons.pause_circle_outline,
                text: 'Detection may pause when the app is minimized or the screen is locked, and may be unavailable on some platforms (such as Web).',
              ),
              const _PrivacyPoint(
                icon: Icons.info_outline,
                text: 'Presence percentage is an estimate of camera visibility — not proof of attention, concentration, or productivity.',
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        if (isReviewMode)
          TextButton(
            key: const Key('privacyDialogCloseButton'),
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text(
              'Close',
              style: TextStyle(color: Colors.white70),
            ),
          )
        else ...[
          TextButton(
            key: const Key('privacyContinueWithoutCameraButton'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(
              'Continue without camera',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            key: const Key('privacyContinueWithCameraButton'),
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00D9C0),
              foregroundColor: const Color(0xFF121026),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Continue and enable camera',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ],
    );
  }
}

class _PrivacyPoint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _PrivacyPoint({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF00D9C0), size: 17),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
