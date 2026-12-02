import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../subjects/data/models/subject_model.dart';
import '../../../subjects/presentation/providers/subjects_provider.dart';
import '../../data/models/syllabus_model.dart';
import '../providers/planner_providers.dart';

class SyllabusScreen extends ConsumerStatefulWidget {
  final String? initialSubjectId;

  const SyllabusScreen({super.key, this.initialSubjectId});

  @override
  ConsumerState<SyllabusScreen> createState() => _SyllabusScreenState();
}

class _SyllabusScreenState extends ConsumerState<SyllabusScreen> {
  String? _selectedSubjectId;

  @override
  void initState() {
    super.initState();
    _selectedSubjectId = widget.initialSubjectId;
  }

  Future<void> _addChapterDialog(String subjectId) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceCard,
        title: const Text('New Chapter', style: TextStyle(color: Colors.white)),
        content: TextField(
          key: const Key('chapterTitleField'),
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'e.g. Chapter 1: Kinematics',
            hintStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = controller.text.trim();
              if (title.isEmpty) return;
              Navigator.pop(ctx);
              await ref.read(syllabusRepositoryProvider).createChapter(
                    subjectId: subjectId,
                    title: title,
                  );
              ref.invalidate(subjectSyllabusProvider(subjectId));
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _addTopicDialog(String subjectId, String chapterId) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceCard,
        title: const Text('New Topic', style: TextStyle(color: Colors.white)),
        content: TextField(
          key: const Key('topicTitleField'),
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'e.g. Projectile Motion',
            hintStyle: TextStyle(color: Colors.white38),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final title = controller.text.trim();
              if (title.isEmpty) return;
              Navigator.pop(ctx);
              await ref.read(syllabusRepositoryProvider).createTopic(
                    chapterId: chapterId,
                    title: title,
                  );
              ref.invalidate(subjectSyllabusProvider(subjectId));
              ref.invalidate(dashboardSummaryProvider);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Completed':
        return AppTheme.growthTeal;
      case 'InProgress':
        return AppTheme.streakAmber;
      default:
        return Colors.white38;
    }
  }

  String _nextStatus(String status) {
    switch (status) {
      case 'NotStarted':
        return 'InProgress';
      case 'InProgress':
        return 'Completed';
      default:
        return 'NotStarted';
    }
  }

  @override
  Widget build(BuildContext context) {
    final subjectsAsync = ref.watch(subjectsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Syllabus Tracker'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: subjectsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text('Error loading subjects: $err',
              style: const TextStyle(color: Colors.white70)),
        ),
        data: (subjects) {
          if (subjects.isEmpty) {
            return const Center(
              child: Text(
                'Create a Subject first to manage its syllabus.',
                style: TextStyle(color: Colors.white60),
              ),
            );
          }

          final activeSubjectId = (_selectedSubjectId != null &&
                  subjects.any((s) => s.id == _selectedSubjectId))
              ? _selectedSubjectId!
              : subjects.first.id;

          final syllabusAsync =
              ref.watch(subjectSyllabusProvider(activeSubjectId));

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: activeSubjectId,
                        dropdownColor: AppTheme.surfaceCard,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Subject',
                          labelStyle: TextStyle(color: Colors.white60),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                        items: subjects
                            .map((Subject s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text(s.name),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedSubjectId = val);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.focusPurple,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                      ),
                      onPressed: () => _addChapterDialog(activeSubjectId),
                      icon: const Icon(Icons.add, color: Colors.white, size: 18),
                      label: const Text(
                        'Chapter',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: syllabusAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, _) => Center(
                    child: Text(
                      'Failed to load syllabus: $err',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                  data: (syllabus) => _buildSyllabusBody(
                    activeSubjectId,
                    syllabus,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSyllabusBody(
    String subjectId,
    SubjectSyllabusModel syllabus,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surfaceCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.focusPurple.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Overall Subject Progress',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '${syllabus.completionPercentage.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: AppTheme.growthTeal,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (syllabus.completionPercentage / 100.0).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.white12,
                color: AppTheme.growthTeal,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                '${syllabus.completedTopics}/${syllabus.totalTopics} completed • ${syllabus.inProgressTopics} in progress • ${syllabus.totalChapters} chapters',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (syllabus.chapters.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                'No chapters yet. Tap + Chapter to build your syllabus.',
                style: TextStyle(color: Colors.white60),
              ),
            ),
          )
        else
          ...List.generate(syllabus.chapters.length, (idx) {
            final chapter = syllabus.chapters[idx];
            return Card(
              color: AppTheme.surfaceCard,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: ExpansionTile(
                initiallyExpanded: true,
                iconColor: Colors.white70,
                collapsedIconColor: Colors.white54,
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        chapter.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${chapter.completionPercentage.toStringAsFixed(0)}%',
                      style: const TextStyle(
                        color: AppTheme.growthTeal,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (idx > 0)
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_upward,
                          size: 18,
                          color: Colors.white54,
                        ),
                        tooltip: 'Move Up',
                        onPressed: () async {
                          final ids = syllabus.chapters.map((c) => c.id).toList();
                          final moved = ids.removeAt(idx);
                          ids.insert(idx - 1, moved);
                          await ref
                              .read(syllabusRepositoryProvider)
                              .reorderChapters(subjectId, ids);
                          ref.invalidate(subjectSyllabusProvider(subjectId));
                        },
                      ),
                    IconButton(
                      icon: const Icon(
                        Icons.add_circle_outline,
                        size: 20,
                        color: AppTheme.focusPurple,
                      ),
                      tooltip: 'Add Topic',
                      onPressed: () => _addTopicDialog(subjectId, chapter.id),
                    ),
                  ],
                ),
                children: [
                  if (chapter.topics.isEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        'No topics yet. Tap + to add a topic.',
                        style: TextStyle(color: Colors.white54, fontSize: 13),
                      ),
                    )
                  else
                    ...chapter.topics.map((topic) {
                      final color = _statusColor(topic.status);
                      return ListTile(
                        dense: true,
                        leading: GestureDetector(
                          onTap: () async {
                            final next = _nextStatus(topic.status);
                            await ref
                                .read(syllabusRepositoryProvider)
                                .updateTopic(
                                  id: topic.id,
                                  title: topic.title,
                                  status: next,
                                );
                            ref.invalidate(subjectSyllabusProvider(subjectId));
                            ref.invalidate(dashboardSummaryProvider);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: color.withValues(alpha: 0.5),
                              ),
                            ),
                            child: Text(
                              topic.status,
                              style: TextStyle(
                                color: color,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          topic.title,
                          style: TextStyle(
                            color: Colors.white,
                            decoration: topic.status == 'Completed'
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        trailing: IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.white38,
                          ),
                          onPressed: () async {
                            await ref
                                .read(syllabusRepositoryProvider)
                                .deleteTopic(topic.id);
                            ref.invalidate(subjectSyllabusProvider(subjectId));
                            ref.invalidate(dashboardSummaryProvider);
                          },
                        ),
                      );
                    }),
                ],
              ),
            );
          }),
      ],
    );
  }
}
