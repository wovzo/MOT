import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../domain/entities/focus_profile.dart';
import '../providers/focus_mode_providers.dart';
import 'app_selection_screen.dart';

class FocusProfileEditorScreen extends ConsumerStatefulWidget {
  final FocusProfile? existingProfile;

  const FocusProfileEditorScreen({super.key, this.existingProfile});

  @override
  ConsumerState<FocusProfileEditorScreen> createState() =>
      _FocusProfileEditorScreenState();
}

class _FocusProfileEditorScreenState
    extends ConsumerState<FocusProfileEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _studyMode;
  late int _durationMinutes;
  late bool _strictMode;
  late bool _isEnabled;
  late List<String> _blockedAppIds;
  late List<String> _allowedAppIds;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existingProfile;
    _nameController = TextEditingController(text: p?.name ?? '');
    _studyMode = p?.studyMode ?? 'DeepFocus';
    _durationMinutes = p?.defaultDurationMinutes ?? 45;
    _strictMode = p?.strictMode ?? false;
    _isEnabled = p?.isEnabled ?? true;
    _blockedAppIds = List<String>.from(p?.blockedAppIds ?? const []);
    _allowedAppIds = List<String>.from(p?.allowedAppIds ?? const []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _openAppSelection(int tabIndex) async {
    final res = await Navigator.push<AppSelectionResult>(
      context,
      MaterialPageRoute(
        builder: (_) => AppSelectionScreen(
          initialBlockedAppIds: _blockedAppIds,
          initialAllowedAppIds: _allowedAppIds,
          initialTabIndex: tabIndex,
        ),
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _blockedAppIds = res.blockedAppIds;
        _allowedAppIds = res.allowedAppIds;
      });
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      final profile = FocusProfile(
        id: widget.existingProfile?.id ??
            'fp-${DateTime.now().toUtc().microsecondsSinceEpoch}',
        name: _nameController.text.trim(),
        studyMode: _studyMode,
        defaultDurationMinutes: _durationMinutes,
        blockedAppIds: _blockedAppIds,
        allowedAppIds: _allowedAppIds,
        strictMode: _strictMode,
        isEnabled: _isEnabled,
        isDefault: widget.existingProfile?.isDefault ?? false,
        updatedAt: DateTime.now().toUtc(),
      );
      final validationError = profile.validate();
      if (validationError != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(validationError)),
          );
        }
        return;
      }
      await ref.read(focusProfilesProvider.notifier).saveProfile(profile);
      if (mounted) Navigator.pop(context, profile);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingProfile != null;
    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Focus Profile' : 'New Focus Profile'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'Profile Name',
                hintText: 'e.g. Deep Study, Board Exam Prep',
                filled: true,
                fillColor: AppTheme.surfaceCard,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter profile name' : null,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Timer Mode',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: FocusProfile.supportedStudyModes.map((mode) {
                      final selected = _studyMode == mode;
                      return ChoiceChip(
                        label: Text(mode),
                        selected: selected,
                        selectedColor: AppTheme.focusPurple,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                        ),
                        onSelected: (_) => setState(() => _studyMode = mode),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Default Session Duration',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '$_durationMinutes min',
                        style: const TextStyle(
                          color: AppTheme.growthTeal,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _durationMinutes.toDouble().clamp(15, 240),
                    min: 15,
                    max: 240,
                    divisions: 45,
                    activeColor: AppTheme.focusPurple,
                    onChanged: (v) =>
                        setState(() => _durationMinutes = v.round()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Application Rules',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.block, color: AppTheme.alertRed),
                    title: const Text('Blocked Applications',
                        style: TextStyle(color: Colors.white)),
                    subtitle: Text(
                      '${_blockedAppIds.length} selected to restrict during session',
                      style: const TextStyle(color: Colors.white60),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: Colors.white54),
                    onTap: () => _openAppSelection(0),
                  ),
                  const Divider(color: Colors.white12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle_outline,
                        color: AppTheme.growthTeal),
                    title: const Text('Allowed Applications',
                        style: TextStyle(color: Colors.white)),
                    subtitle: Text(
                      '${_allowedAppIds.length} essential apps explicitly allowed',
                      style: const TextStyle(color: Colors.white60),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: Colors.white54),
                    onTap: () => _openAppSelection(1),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Strict Mode',
                        style: TextStyle(color: Colors.white)),
                    subtitle: const Text(
                      'Highlights strict focus rules (never blocks emergency calling or system exit).',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    value: _strictMode,
                    activeThumbColor: AppTheme.streakAmber,
                    onChanged: (v) => setState(() => _strictMode = v),
                  ),
                  const Divider(color: Colors.white12, height: 1),
                  SwitchListTile(
                    title: const Text('Enable Profile',
                        style: TextStyle(color: Colors.white)),
                    value: _isEnabled,
                    activeThumbColor: AppTheme.growthTeal,
                    onChanged: (v) => setState(() => _isEnabled = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.focusPurple,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(isEditing ? 'Save Changes' : 'Create Focus Profile'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
