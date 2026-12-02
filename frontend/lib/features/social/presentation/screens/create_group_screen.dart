import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../providers/study_groups_providers.dart';

class CreateStudyGroupScreen extends ConsumerStatefulWidget {
  const CreateStudyGroupScreen({super.key});

  @override
  ConsumerState<CreateStudyGroupScreen> createState() =>
      _CreateStudyGroupScreenState();
}

class _CreateStudyGroupScreenState
    extends ConsumerState<CreateStudyGroupScreen> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _categoryController = TextEditingController();
  String _visibility = 'Public';
  String _joinPolicy = 'Open';
  int _maxMembers = 50;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a study group name.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref.read(studyGroupsRepositoryProvider).createGroup(
            name: name,
            description: _descController.text.trim().isEmpty
                ? null
                : _descController.text.trim(),
            subjectCategory: _categoryController.text.trim().isEmpty
                ? null
                : _categoryController.text.trim(),
            visibility: _visibility,
            joinPolicy: _visibility == 'Private' ? 'ApprovalRequired' : _joinPolicy,
            maxMembers: _maxMembers,
          );
      ref.invalidate(myStudyGroupsProvider);
      ref.invalidate(discoverPublicGroupsProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Create Study Group'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextField(
                key: const Key('groupNameField'),
                controller: _nameController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Group Name',
                  labelStyle: TextStyle(color: Colors.white60),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: AppTheme.focusPurple),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descController,
                maxLines: 3,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Description (Optional)',
                  labelStyle: TextStyle(color: Colors.white60),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _categoryController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Subject / Category (e.g. Mathematics, Coding)',
                  labelStyle: TextStyle(color: Colors.white60),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Visibility',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Public', label: Text('Public')),
                  ButtonSegment(value: 'Private', label: Text('Private')),
                ],
                selected: {_visibility},
                onSelectionChanged: (s) =>
                    setState(() => _visibility = s.first),
              ),
              if (_visibility == 'Public') ...[
                const SizedBox(height: 16),
                const Text(
                  'Join Policy',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'Open', label: Text('Open Join')),
                    ButtonSegment(
                      value: 'ApprovalRequired',
                      label: Text('Approval Required'),
                    ),
                  ],
                  selected: {_joinPolicy},
                  onSelectionChanged: (s) =>
                      setState(() => _joinPolicy = s.first),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Private groups are hidden from discovery and require invitations.',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Maximum Members',
                    style: TextStyle(color: Colors.white),
                  ),
                  Text(
                    '$_maxMembers',
                    style: const TextStyle(
                      color: AppTheme.growthTeal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _maxMembers.toDouble(),
                min: 5,
                max: 200,
                divisions: 39,
                activeColor: AppTheme.focusPurple,
                onChanged: (v) => setState(() => _maxMembers = v.round()),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.focusPurple,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Create Group',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
