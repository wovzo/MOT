import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../subjects/presentation/providers/subjects_provider.dart';
import '../../data/models/exam_model.dart';
import '../providers/planner_providers.dart';

class ExamsScreen extends ConsumerStatefulWidget {
  const ExamsScreen({super.key});

  @override
  ConsumerState<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends ConsumerState<ExamsScreen> {
  Future<void> _showExamDialog({ExamModel? existing}) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final descController =
        TextEditingController(text: existing?.description ?? '');
    final hoursController = TextEditingController(
      text: (existing?.targetHours ?? 10).toString(),
    );
    DateTime selectedDate =
        existing?.examDate ?? DateTime.now().add(const Duration(days: 7));
    String? selectedSubjectId = existing?.subjectId;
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'Schedule Exam' : 'Edit Exam',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('examNameField'),
                  controller: nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Exam Name',
                    labelStyle: TextStyle(color: Colors.white60),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppTheme.focusPurple),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Notes / Syllabus Scope (Optional)',
                    labelStyle: TextStyle(color: Colors.white60),
                    enabledBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: BorderSide(color: AppTheme.focusPurple),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (subjects.isNotEmpty)
                  DropdownButtonFormField<String?>(
                    initialValue: subjects.any((s) => s.id == selectedSubjectId)
                        ? selectedSubjectId
                        : null,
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
                        child: Text('General / No Subject'),
                      ),
                      ...subjects.map(
                        (s) => DropdownMenuItem<String?>(
                          value: s.id,
                          child: Text(s.name),
                        ),
                      ),
                    ],
                    onChanged: (val) =>
                        setSheetState(() => selectedSubjectId = val),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.event, color: AppTheme.growthTeal),
                        label: Text(
                          '${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
                          style: const TextStyle(color: Colors.white),
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: sheetCtx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now()
                                .subtract(const Duration(days: 365)),
                            lastDate:
                                DateTime.now().add(const Duration(days: 1095)),
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = DateTime(
                                  picked.year,
                                  picked.month,
                                  picked.day,
                                  9,
                                  0,
                                ));
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: hoursController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Target Hrs',
                          labelStyle: TextStyle(color: Colors.white60),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.focusPurple,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty) return;
                    final targetHours =
                        int.tryParse(hoursController.text.trim()) ?? 0;
                    Navigator.pop(sheetCtx);
                    final repo = ref.read(examRepositoryProvider);
                    if (existing == null) {
                      await repo.createExam(
                        name: name,
                        description: descController.text.trim().isEmpty
                            ? null
                            : descController.text.trim(),
                        subjectId: selectedSubjectId,
                        examDate: selectedDate,
                        targetHours: targetHours,
                      );
                    } else {
                      await repo.updateExam(
                        id: existing.id,
                        name: name,
                        description: descController.text.trim().isEmpty
                            ? null
                            : descController.text.trim(),
                        subjectId: selectedSubjectId,
                        examDate: selectedDate,
                        targetHours: targetHours,
                      );
                    }
                    ref.invalidate(examsProvider);
                    ref.invalidate(dashboardSummaryProvider);
                  },
                  child: Text(
                    existing == null ? 'Create Exam' : 'Save Changes',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _countdownLabel(ExamModel exam) {
    if (exam.isCompleted) return 'Completed';
    if (exam.isToday || exam.daysRemaining == 0) return 'TODAY';
    if (exam.daysRemaining > 0) return 'In ${exam.daysRemaining}d';
    return '${exam.daysRemaining.abs()}d ago';
  }

  Color _countdownColor(ExamModel exam) {
    if (exam.isCompleted) return AppTheme.growthTeal;
    if (exam.isToday || exam.daysRemaining <= 3 && exam.daysRemaining >= 0) {
      return AppTheme.alertRed;
    }
    if (exam.daysRemaining < 0) return Colors.white38;
    return AppTheme.streakAmber;
  }

  @override
  Widget build(BuildContext context) {
    final examsAsync = ref.watch(examsProvider);

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Exam Countdown'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.focusPurple,
        onPressed: () => _showExamDialog(),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Exam', style: TextStyle(color: Colors.white)),
      ),
      body: examsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Could not load exams: $err',
            style: const TextStyle(color: Colors.white70),
          ),
        ),
        data: (exams) {
          if (exams.isEmpty) {
            return const Center(
              child: Text(
                'No exams scheduled yet.\nTap + Add Exam to start counting down.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 15),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
            itemCount: exams.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final exam = exams[index];
              final badgeColor = _countdownColor(exam);
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: badgeColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: exam.isCompleted,
                      activeColor: AppTheme.growthTeal,
                      onChanged: (_) async {
                        await ref
                            .read(examRepositoryProvider)
                            .toggleExam(exam.id);
                        ref.invalidate(examsProvider);
                        ref.invalidate(dashboardSummaryProvider);
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            exam.name,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              decoration: exam.isCompleted
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (exam.subjectName != null)
                                Text(
                                  exam.subjectName!,
                                  style: const TextStyle(
                                    color: AppTheme.growthTeal,
                                    fontSize: 12,
                                  ),
                                ),
                              Text(
                                '${exam.examDate.toLocal().year}-${exam.examDate.toLocal().month.toString().padLeft(2, '0')}-${exam.examDate.toLocal().day.toString().padLeft(2, '0')}',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 12,
                                ),
                              ),
                              if (exam.targetHours > 0)
                                Text(
                                  'Goal: ${exam.targetHours}h',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _countdownLabel(exam),
                        style: TextStyle(
                          color: badgeColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert, color: Colors.white54),
                      color: AppTheme.surfaceCard,
                      onSelected: (action) async {
                        if (action == 'edit') {
                          await _showExamDialog(existing: exam);
                        } else if (action == 'delete') {
                          await ref
                              .read(examRepositoryProvider)
                              .deleteExam(exam.id);
                          ref.invalidate(examsProvider);
                          ref.invalidate(dashboardSummaryProvider);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit', style: TextStyle(color: Colors.white)),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(color: AppTheme.alertRed),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
