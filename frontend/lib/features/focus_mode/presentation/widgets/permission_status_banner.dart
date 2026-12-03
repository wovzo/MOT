import 'package:flutter/material.dart';
import '../../../../core/theme.dart';
import '../../domain/entities/focus_restriction_state.dart';

class PermissionStatusBanner extends StatelessWidget {
  final FocusPlatformCapabilities capabilities;
  final VoidCallback? onGrantPermissions;
  final VoidCallback? onOpenSettings;

  const PermissionStatusBanner({
    super.key,
    required this.capabilities,
    this.onGrantPermissions,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final (Color accent, IconData icon, String title) =
        switch (capabilities.status) {
      PlatformCapabilityStatus.supported => (
          AppTheme.growthTeal,
          Icons.verified_user_outlined,
          'App Restrictions Supported',
        ),
      PlatformCapabilityStatus.supportedWithLimitations => (
          AppTheme.growthTeal,
          Icons.shield_outlined,
          'App Restrictions Supported (With OS Limitations)',
        ),
      PlatformCapabilityStatus.permissionRequired => (
          AppTheme.streakAmber,
          Icons.lock_open_outlined,
          'Permissions Required for App Blocking',
        ),
      PlatformCapabilityStatus.requiresEntitlement => (
          AppTheme.streakAmber,
          Icons.apple,
          'iOS Screen Time Entitlement Required',
        ),
      PlatformCapabilityStatus.unsupported => (
          Colors.lightBlueAccent,
          Icons.info_outline,
          'External App Blocking Unsupported',
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            capabilities.explanation,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          if (capabilities.requiredPermissions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: capabilities.requiredPermissions
                  .map(
                    (perm) => Chip(
                      label: Text(
                        perm,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                      backgroundColor: Colors.white10,
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
          ],
          if (capabilities.status ==
              PlatformCapabilityStatus.permissionRequired) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onGrantPermissions != null)
                  ElevatedButton.icon(
                    onPressed: onGrantPermissions,
                    icon: const Icon(Icons.security, size: 16),
                    label: const Text('Grant Permissions'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.black,
                    ),
                  ),
                if (onOpenSettings != null)
                  OutlinedButton.icon(
                    onPressed: onOpenSettings,
                    icon: const Icon(Icons.settings_outlined, size: 16),
                    label: const Text('Open Settings'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
