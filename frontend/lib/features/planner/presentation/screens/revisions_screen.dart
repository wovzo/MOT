import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../subjects/presentation/providers/subjects_provider.dart';
import '../../data/models/revision_model.dart';
import '../providers/planner_providers.dart';

class RevisionsScreen extends ConsumerStatefulWidget {
  const RevisionsScreen({super.key});

  @override
  ConsumerState<RevisionsScreen> createState() => _RevisionsScreenState();
}

class _RevisionsScreenState extends ConsumerState<RevisionsScreen> {
  String _filter = 'All'; // All, Upcoming, Overdue, Completed

  Future<void> _showRevisionDialog({RevisionModel? existing}) async {
    final titleController = TextEditingController(text: existing?.title ?? '');
    DateTime scheduledAt =
        existing?.scheduledAt ?? DateTime.now().add(const Duration(days: 1));
    String? subjectId = existing?.subjectId;
    final subjects = ref.read(subjectsProvider).valueOrNull ?? [];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Schedule Revision' : 'Reschedule Revision',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('revisionTitleField'),
                controller: titleController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Revision Topic / Goal',
                  labelStyle: TextStyle(color: Colors.white60),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white24),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (existing == null && subjects.isNotEmpty)
                DropdownButtonFormField<String?>(
                  initialValue: subjectId,
                  dropdownColor: AppTheme.surfaceCard,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Subject (Optional)',
                    labelStyle: TextStyle(color: Colors.white60),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('General'),
                    ),
                    ...subjects.map(
                      (s) => DropdownMenuItem<String?>(
                        value: s.id,
                        child: Text(s.name),
                      ),
                    ),
                  ],
                  onChanged: (v) => setSheetState(() => subjectId = v),
                ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.schedule, color: AppTheme.growthTeal),
                label: Text(
                  '${scheduledAt.toLocal().year}-${scheduledAt.toLocal().month.toString().padLeft(2, '0')}-${scheduledAt.toLocal().day.toString().padLeft(2, '0')} ${scheduledAt.toLocal().hour.toString().padLeft(2, '0')}:${scheduledAt.toLocal().minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(color: Colors.white),
                ),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: sheetCtx,
                    initialDate: scheduledAt,
                    firstDate:
                        DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && sheetCtx.mounted) {
                    final time = await showTimePicker(
                      context: sheetCtx,
                      initialTime: TimeOfDay.fromDateTime(scheduledAt),
                    );
                    setSheetState(() {
                      scheduledAt = DateTime(
                        picked.year,
                        picked.month,
                        picked.day,
                        time?.hour ?? scheduledAt.hour,
                        time?.minute ?? scheduledAt.minute,
                      );
                    });
                  }
                },
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.focusPurple,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  final title = titleController.text.trim();
                  if (title.isEmpty) return;
                  Navigator.pop(sheetCtx);
                  final repo = ref.read(revisionRepositoryProvider);
                  if (existing == null) {
                    await repo.createRevision(
                      title: title,
                      subjectId: subjectId,
                      scheduledAt: scheduledAt,
                    );
                  } else {
                    await repo.updateRevision(
                      id: existing.id,
                      title: title,
                      scheduledAt: scheduledAt,
                    );
                  }
                  ref.invalidate(revisionsProvider);
                  ref.invalidate(dashboardSummaryProvider);
                },
                child: Text(
                  existing == null ? 'Schedule' : 'Save',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final revisionsAsync = ref.watch(revisionsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Revision Schedule'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.focusPurple,
        onPressed: () => _showRevisionDialog(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Schedule Revision',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: ['All', 'Upcoming', 'Overdue', 'Completed'].map((f) {
                final selected = _filter == f;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: selected,
                    selectedColor: AppTheme.focusPurple,
                    backgroundColor: AppTheme.surfaceCard,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : Colors.white70,
                    ),
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: revisionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Failed to load revisions: $err',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
              data: (items) {
                final filtered = items.where((r) {
                  if (_filter == 'Upcoming') return !r.isCompleted && !r.isOverdue;
                  if (_filter == 'Overdue') return r.isOverdue;
                  if (_filter == 'Completed') return r.isCompleted;
                  return true;
                }).toList();

                if (filtered.isEmpty) {
                  return const Center(
                    child: Text(
                      'No revisions in this filter.',
                      style: TextStyle(color: Colors.white60),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final rev = filtered[idx];
                    final statusColor = rev.isCompleted
                        ? AppTheme.growthTeal
                        : (rev.isOverdue
                            ? AppTheme.alertRed
                            : AppTheme.streakAmber);
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                          value: rev.isCompleted,
                          activeColor: AppTheme.growthTeal,
                          onChanged: (_) async {
                            await ref
                                .read(revisionRepositoryProvider)
                                .toggleRevision(rev.id);
                            ref.invalidate(revisionsProvider);
                            ref.invalidate(dashboardSummaryProvider);
                          },
                        ),
                        title: Text(
                          rev.title,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            decoration: rev.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Text(
                          '${rev.subjectName != null ? "${rev.subjectName} • " : ""}${rev.scheduledAt.toLocal().year}-${rev.scheduledAt.toLocal().month.toString().padLeft(2, '0')}-${rev.scheduledAt.toLocal().day.toString().padLeft(2, '0')}${rev.isOverdue ? " • OVERDUE" : ""}',
                          style: TextStyle(
                            color: rev.isOverdue
                                ? AppTheme.alertRed
                                : Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.edit_calendar,
                                color: Colors.white60,
                                size: 20,
                              ),
                              onPressed: () =>
                                  _showRevisionDialog(existing: rev),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.white38,
                                size: 20,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(revisionRepositoryProvider)
                                    .deleteRevision(rev.id);
                                ref.invalidate(revisionsProvider);
                                ref.invalidate(dashboardSummaryProvider);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
