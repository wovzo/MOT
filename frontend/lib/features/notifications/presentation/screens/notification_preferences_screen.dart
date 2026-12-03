import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../data/models/notification_models.dart';
import '../providers/notifications_providers.dart';

class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends ConsumerState<NotificationPreferencesScreen> {
  NotificationPreferenceModel? _draft;
  bool _saving = false;

  Future<void> _save() async {
    if (_draft == null) return;
    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(notificationsRepositoryProvider)
          .updatePreferences(_draft!);
      if (mounted) {
        setState(() => _draft = updated);
        ref.invalidate(notificationPreferencesProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification preferences saved.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefAsync = ref.watch(notificationPreferencesProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Notification Preferences'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_draft != null)
            TextButton(
              onPressed: _saving ? null : _save,
              child: const Text('Save', style: TextStyle(color: AppTheme.growthTeal)),
            ),
        ],
      ),
      body: prefAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text('Error loading preferences: $err',
              style: const TextStyle(color: Colors.white70)),
        ),
        data: (loaded) {
          final pref = _draft ?? loaded;
          _draft ??= loaded;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SwitchListTile(
                    tileColor: AppTheme.surfaceCard,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    title: const Text(
                      'Enable All Notifications',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: const Text(
                      'Master switch for all in-app & scheduled reminders',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    value: pref.masterEnabled,
                    activeTrackColor: AppTheme.focusPurple,
                    onChanged: (v) =>
                        setState(() => _draft = pref.copyWith(masterEnabled: v)),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Categories',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _catTile('Friends', 'Friend requests & acceptances',
                      pref.friendsEnabled, pref.masterEnabled,
                      (v) => _draft = pref.copyWith(friendsEnabled: v)),
                  _catTile('Study Groups', 'Invites, join requests & roles',
                      pref.groupsEnabled, pref.masterEnabled,
                      (v) => _draft = pref.copyWith(groupsEnabled: v)),
                  _catTile('Tasks', 'Due soon & overdue task reminders',
                      pref.tasksEnabled, pref.masterEnabled,
                      (v) => _draft = pref.copyWith(tasksEnabled: v)),
                  _catTile('Exams', 'Approaching exam countdown alerts',
                      pref.examsEnabled, pref.masterEnabled,
                      (v) => _draft = pref.copyWith(examsEnabled: v)),
                  _catTile('Revisions', 'Scheduled & overdue revision alerts',
                      pref.revisionsEnabled, pref.masterEnabled,
                      (v) => _draft = pref.copyWith(revisionsEnabled: v)),
                  _catTile('Study Reminders', 'Daily study goal reminders',
                      pref.studyRemindersEnabled, pref.masterEnabled,
                      (v) => _draft = pref.copyWith(studyRemindersEnabled: v)),
                  const SizedBox(height: 16),
                  if (!kIsWeb)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.notifications_active,
                          color: AppTheme.growthTeal),
                      label: const Text(
                        'Request Device Notification Permission',
                        style: TextStyle(color: Colors.white),
                      ),
                      onPressed: () async {
                        final ok = await ref
                            .read(localNotificationServiceProvider)
                            .requestPermissions();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? 'Device notification permission granted.'
                                    : 'Notification permission not granted.',
                              ),
                            ),
                          );
                        }
                      },
                    ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.focusPurple,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving ? 'Saving...' : 'Save Preferences',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _catTile(
    String title,
    String subtitle,
    bool value,
    bool masterEnabled,
    NotificationPreferenceModel Function(bool) updater,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SwitchListTile(
        tileColor: AppTheme.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        subtitle: Text(subtitle,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        value: value,
        activeTrackColor: AppTheme.growthTeal,
        onChanged: masterEnabled ? (v) => setState(() => updater(v)) : null,
      ),
    );
  }
}
