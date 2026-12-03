import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../domain/entities/focus_profile.dart';
import '../providers/focus_mode_providers.dart';
import '../widgets/permission_status_banner.dart';
import 'active_focus_session_screen.dart';
import 'focus_profile_editor_screen.dart';

class FocusModeScreen extends ConsumerWidget {
  const FocusModeScreen({super.key});

  Future<void> _confirmAndStartSession(
    BuildContext context,
    WidgetRef ref,
    FocusProfile profile,
  ) async {
    int selectedDuration = profile.defaultDurationMinutes;
    String selectedMode = profile.studyMode;
    bool userConsented = true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppTheme.surfaceCard,
          title: Text(
            'Start ${profile.name}',
            style: const TextStyle(color: Colors.white),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Blocked apps: ${profile.blockedAppIds.length} • Allowed apps: ${profile.allowedAppIds.length}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Pause releases restrictions; resume reactivates supported restrictions; ending or cancelling releases all restrictions.',
                  style: TextStyle(color: Colors.white60, fontSize: 12),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: selectedMode,
                  dropdownColor: AppTheme.midnightBase,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Timer Mode'),
                  items: FocusProfile.supportedStudyModes
                      .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedMode = v);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Duration',
                        style: TextStyle(color: Colors.white70)),
                    Text('$selectedDuration min',
                        style: const TextStyle(
                            color: AppTheme.growthTeal,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
                Slider(
                  value: selectedDuration.toDouble().clamp(15, 240),
                  min: 15,
                  max: 240,
                  divisions: 45,
                  onChanged: (v) =>
                      setDialogState(() => selectedDuration = v.round()),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: userConsented,
                  onChanged: (v) =>
                      setDialogState(() => userConsented = v ?? false),
                  title: const Text(
                    'I authorize MOT to start this focus session and apply supported restrictions.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed:
                  userConsented ? () => Navigator.pop(ctx, true) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.focusPurple,
                foregroundColor: Colors.white,
              ),
              child: const Text('Start Session'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final started = await ref
        .read(focusSessionControllerProvider.notifier)
        .startFocusSession(
          profile: profile,
          durationMinutesOverride: selectedDuration,
          studyModeOverride: selectedMode,
        );

    if (!context.mounted) return;
    if (started) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ActiveFocusSessionScreen()),
      );
    } else {
      final err = ref.read(focusSessionControllerProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'Failed to start focus session.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capsAsync = ref.watch(focusPlatformCapabilitiesProvider);
    final profilesAsync = ref.watch(focusProfilesProvider);
    final sessionState = ref.watch(focusSessionControllerProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 800;

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Focus Mode'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Create Profile',
            icon: const Icon(Icons.add_circle_outline,
                color: AppTheme.growthTeal),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const FocusProfileEditorScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (sessionState.recoveryMessage != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.growthTeal.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                sessionState.recoveryMessage!,
                style:
                    const TextStyle(color: AppTheme.growthTeal, fontSize: 13),
              ),
            ),
          ],
          if (sessionState.hasActiveSession) ...[
            Material(
              color: AppTheme.focusPurple.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                leading: const Icon(Icons.timer, color: AppTheme.growthTeal),
                title: Text(
                  'Active: ${sessionState.activeRestriction?.profileName ?? sessionState.activeSession!.title}',
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  sessionState.activeRestriction?.statusMessage ??
                      'Tap to view active focus session',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                trailing: const Icon(Icons.arrow_forward_ios,
                    color: Colors.white70, size: 16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ActiveFocusSessionScreen()),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
          ],
          capsAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => const SizedBox.shrink(),
            data: (caps) => PermissionStatusBanner(
              capabilities: caps,
              onGrantPermissions: () async {
                await ref
                    .read(appRestrictionServiceProvider)
                    .requestRequiredPermissions();
                ref.invalidate(focusPlatformCapabilitiesProvider);
              },
              onOpenSettings: () async {
                await ref
                    .read(appRestrictionServiceProvider)
                    .openPlatformPermissionSettings();
              },
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Focus Profiles',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const FocusProfileEditorScreen()),
                  );
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New Profile'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          profilesAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(color: AppTheme.focusPurple),
              ),
            ),
            error: (err, _) => Text(
              'Failed to load profiles: $err',
              style: const TextStyle(color: AppTheme.alertRed),
            ),
            data: (profiles) {
              if (profiles.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No focus profiles yet. Tap New Profile to create one.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  ),
                );
              }
              if (isWide) {
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.85,
                  ),
                  itemCount: profiles.length,
                  itemBuilder: (ctx, i) =>
                      _buildProfileCard(ctx, ref, profiles[i]),
                );
              }
              return Column(
                children: profiles
                    .map((p) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _buildProfileCard(context, ref, p),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfileCard(
      BuildContext context, WidgetRef ref, FocusProfile profile) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: profile.strictMode
              ? AppTheme.streakAmber.withValues(alpha: 0.4)
              : Colors.white10,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  profile.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Switch(
                value: profile.isEnabled,
                activeThumbColor: AppTheme.growthTeal,
                onChanged: (v) {
                  ref
                      .read(focusProfilesProvider.notifier)
                      .toggleEnabled(profile.id, v);
                },
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _badge('${profile.studyMode} • ${profile.defaultDurationMinutes}m',
                  AppTheme.focusPurple),
              _badge('${profile.blockedAppIds.length} blocked',
                  AppTheme.alertRed),
              _badge('${profile.allowedAppIds.length} allowed',
                  AppTheme.growthTeal),
              if (profile.strictMode)
                _badge('Strict', AppTheme.streakAmber),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: profile.isEnabled
                      ? () => _confirmAndStartSession(context, ref, profile)
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Start Focus Session'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.focusPurple,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Edit Profile',
                icon: const Icon(Icons.edit_outlined, color: Colors.white70),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          FocusProfileEditorScreen(existingProfile: profile),
                    ),
                  );
                },
              ),
              if (!profile.isDefault)
                IconButton(
                  tooltip: 'Delete Profile',
                  icon: const Icon(Icons.delete_outline,
                      color: AppTheme.alertRed),
                  onPressed: () {
                    ref
                        .read(focusProfilesProvider.notifier)
                        .deleteProfile(profile.id);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
