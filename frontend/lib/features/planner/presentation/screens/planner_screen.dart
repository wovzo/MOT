import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../subjects/presentation/providers/subjects_provider.dart';
import '../../../tasks/data/models/daily_task.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/revision_model.dart';
import '../providers/planner_providers.dart';
import 'exams_screen.dart';
import 'revisions_screen.dart';
import 'syllabus_screen.dart';

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  bool _isSameDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  DateTime _dayOnly(DateTime dt) {
    final l = dt.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  Future<void> _showQuickAddSheet(
    BuildContext context,
    WidgetRef ref,
    DateTime selectedDate,
  ) async {
    final titleController = TextEditingController();
    String itemType = 'Task'; // Task, Exam, Revision
    String priority = 'Medium';
    String recurrence = 'None';
    String? subjectId;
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
                  'Plan for ${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'Task', label: Text('Task')),
                    ButtonSegment(value: 'Exam', label: Text('Exam')),
                    ButtonSegment(value: 'Revision', label: Text('Revision')),
                  ],
                  selected: {itemType},
                  onSelectionChanged: (s) =>
                      setSheetState(() => itemType = s.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('plannerQuickTitleField'),
                  controller: titleController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: '$itemType Title',
                    labelStyle: const TextStyle(color: Colors.white60),
                    enabledBorder: const OutlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                  ),
                ),
                if (subjects.isNotEmpty) ...[
                  const SizedBox(height: 12),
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
                        child: Text('None'),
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
                ],
                if (itemType == 'Task') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: priority,
                          dropdownColor: AppTheme.surfaceCard,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(
                            labelText: 'Priority',
                            labelStyle: TextStyle(color: Colors.white60),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.white24),
                            ),
                          ),
                          items: ['Low', 'Medium', 'High']
                              .map((p) =>
                                  DropdownMenuItem(value: p, child: Text(p)))
                              .toList(),
                          onChanged: (v) =>
                              setSheetState(() => priority = v ?? 'Medium'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: recurrence,
                          dropdownColor: AppTheme.surfaceCard,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(
                            labelText: 'Repeat',
                            labelStyle: TextStyle(color: Colors.white60),
                            enabledBorder: OutlineInputBorder(
                              borderSide: BorderSide(color: Colors.white24),
                            ),
                          ),
                          items: ['None', 'Daily', 'Weekly', 'Monthly']
                              .map((r) =>
                                  DropdownMenuItem(value: r, child: Text(r)))
                              .toList(),
                          onChanged: (v) =>
                              setSheetState(() => recurrence = v ?? 'None'),
                        ),
                      ),
                    ],
                  ),
                ],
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
                    if (itemType == 'Task') {
                      await ref.read(taskRepositoryProvider).createTask(
                            title,
                            null,
                            subjectId: subjectId,
                            priority: priority,
                            dueDate: DateTime(
                              selectedDate.year,
                              selectedDate.month,
                              selectedDate.day,
                              18,
                              0,
                            ),
                            recurrenceType: recurrence,
                          );
                      ref.invalidate(tasksProvider);
                    } else if (itemType == 'Exam') {
                      await ref.read(examRepositoryProvider).createExam(
                            name: title,
                            subjectId: subjectId,
                            examDate: DateTime(
                              selectedDate.year,
                              selectedDate.month,
                              selectedDate.day,
                              9,
                              0,
                            ),
                          );
                      ref.invalidate(examsProvider);
                    } else {
                      await ref.read(revisionRepositoryProvider).createRevision(
                            title: title,
                            subjectId: subjectId,
                            scheduledAt: DateTime(
                              selectedDate.year,
                              selectedDate.month,
                              selectedDate.day,
                              16,
                              0,
                            ),
                          );
                      ref.invalidate(revisionsProvider);
                    }
                    ref.invalidate(dashboardSummaryProvider);
                  },
                  child: Text(
                    'Add $itemType',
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(plannerSelectedDateProvider);
    final mode = ref.watch(plannerCalendarModeProvider);
    final tasks = ref.watch(tasksProvider).valueOrNull ?? [];
    final exams = ref.watch(examsProvider).valueOrNull ?? [];
    final revisions = ref.watch(revisionsProvider).valueOrNull ?? [];
    final sessions =
        ref.watch(dashboardSummaryProvider).valueOrNull?.recentSessions ?? [];

    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Study Planner'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.today, color: AppTheme.growthTeal),
            tooltip: 'Jump to Today',
            onPressed: () {
              final now = DateTime.now();
              ref.read(plannerSelectedDateProvider.notifier).state =
                  DateTime(now.year, now.month, now.day);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.focusPurple,
        onPressed: () => _showQuickAddSheet(context, ref, selectedDate),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Plan Item', style: TextStyle(color: Colors.white)),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;

          final headerControls = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildModuleShortcuts(context),
              const SizedBox(height: 12),
              _buildModeAndDateControls(ref, mode, selectedDate),
              const SizedBox(height: 12),
              if (mode == PlannerCalendarMode.weekly)
                _buildWeeklyStrip(
                  ref,
                  selectedDate,
                  tasks,
                  exams,
                  revisions,
                  sessions,
                )
              else if (mode == PlannerCalendarMode.monthly)
                _buildMonthlyGrid(
                  ref,
                  selectedDate,
                  tasks,
                  exams,
                  revisions,
                  sessions,
                ),
            ],
          );

          final agenda = _buildDayAgenda(
            selectedDate,
            tasks,
            exams,
            revisions,
            sessions,
          );

          if (isWide) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: SingleChildScrollView(child: headerControls),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    flex: 5,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(bottom: 80),
                      child: agenda,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
            children: [
              headerControls,
              const SizedBox(height: 16),
              agenda,
            ],
          );
        },
      ),
    );
  }

  Widget _buildModuleShortcuts(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ActionChip(
          avatar: const Icon(Icons.timer_outlined, size: 18, color: AppTheme.streakAmber),
          label: const Text('Exams', style: TextStyle(color: Colors.white)),
          backgroundColor: AppTheme.surfaceCard,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ExamsScreen()),
          ),
        ),
        ActionChip(
          avatar: const Icon(Icons.menu_book_rounded, size: 18, color: AppTheme.growthTeal),
          label: const Text('Syllabus', style: TextStyle(color: Colors.white)),
          backgroundColor: AppTheme.surfaceCard,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SyllabusScreen()),
          ),
        ),
        ActionChip(
          avatar: const Icon(Icons.history_edu, size: 18, color: AppTheme.focusPurple),
          label: const Text('Revisions', style: TextStyle(color: Colors.white)),
          backgroundColor: AppTheme.surfaceCard,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RevisionsScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildModeAndDateControls(
    WidgetRef ref,
    PlannerCalendarMode mode,
    DateTime selectedDate,
  ) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<PlannerCalendarMode>(
          segments: const [
            ButtonSegment(
              value: PlannerCalendarMode.daily,
              label: Text('Daily'),
            ),
            ButtonSegment(
              value: PlannerCalendarMode.weekly,
              label: Text('Weekly'),
            ),
            ButtonSegment(
              value: PlannerCalendarMode.monthly,
              label: Text('Monthly'),
            ),
          ],
          selected: {mode},
          onSelectionChanged: (s) =>
              ref.read(plannerCalendarModeProvider.notifier).state = s.first,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left, color: Colors.white),
              onPressed: () {
                final delta = mode == PlannerCalendarMode.monthly
                    ? DateTime(selectedDate.year, selectedDate.month - 1, 1)
                    : selectedDate.subtract(
                        Duration(days: mode == PlannerCalendarMode.weekly ? 7 : 1),
                      );
                ref.read(plannerSelectedDateProvider.notifier).state = delta;
              },
            ),
            Text(
              '${months[selectedDate.month - 1]} ${selectedDate.day}, ${selectedDate.year}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right, color: Colors.white),
              onPressed: () {
                final delta = mode == PlannerCalendarMode.monthly
                    ? DateTime(selectedDate.year, selectedDate.month + 1, 1)
                    : selectedDate.add(
                        Duration(days: mode == PlannerCalendarMode.weekly ? 7 : 1),
                      );
                ref.read(plannerSelectedDateProvider.notifier).state = delta;
              },
            ),
          ],
        ),
      ],
    );
  }

  int _countItemsForDay(
    DateTime day,
    List<DailyTask> tasks,
    List<ExamModel> exams,
    List<RevisionModel> revisions,
    List<StudySession> sessions,
  ) {
    int count = 0;
    count += tasks
        .where((t) => t.dueDate != null && _isSameDay(t.dueDate!, day))
        .length;
    count += exams.where((e) => _isSameDay(e.examDate, day)).length;
    count += revisions.where((r) => _isSameDay(r.scheduledAt, day)).length;
    count += sessions.where((s) => _isSameDay(s.startTime, day)).length;
    return count;
  }

  Widget _buildWeeklyStrip(
    WidgetRef ref,
    DateTime selectedDate,
    List<DailyTask> tasks,
    List<ExamModel> exams,
    List<RevisionModel> revisions,
    List<StudySession> sessions,
  ) {
    final startOfWeek =
        selectedDate.subtract(Duration(days: selectedDate.weekday - 1));
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Row(
      children: List.generate(7, (i) {
        final day = _dayOnly(startOfWeek.add(Duration(days: i)));
        final isSelected = _isSameDay(day, selectedDate);
        final count = _countItemsForDay(day, tasks, exams, revisions, sessions);
        return Expanded(
          child: GestureDetector(
            onTap: () =>
                ref.read(plannerSelectedDateProvider.notifier).state = day,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.focusPurple : AppTheme.surfaceCard,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    labels[i],
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${day.day}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: count > 0
                          ? AppTheme.growthTeal
                          : Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildMonthlyGrid(
    WidgetRef ref,
    DateTime selectedDate,
    List<DailyTask> tasks,
    List<ExamModel> exams,
    List<RevisionModel> revisions,
    List<StudySession> sessions,
  ) {
    final firstOfMonth = DateTime(selectedDate.year, selectedDate.month, 1);
    final daysInMonth =
        DateTime(selectedDate.year, selectedDate.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1;
    final totalCells = leadingBlanks + daysInMonth;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: totalCells,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 1.0,
      ),
      itemBuilder: (context, idx) {
        if (idx < leadingBlanks) return const SizedBox.shrink();
        final dayNum = idx - leadingBlanks + 1;
        final day = DateTime(selectedDate.year, selectedDate.month, dayNum);
        final isSelected = _isSameDay(day, selectedDate);
        final count = _countItemsForDay(day, tasks, exams, revisions, sessions);
        return GestureDetector(
          onTap: () =>
              ref.read(plannerSelectedDateProvider.notifier).state = day,
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.focusPurple : AppTheme.surfaceCard,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$dayNum',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (count > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.growthTeal.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: AppTheme.growthTeal,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDayAgenda(
    DateTime selectedDate,
    List<DailyTask> tasks,
    List<ExamModel> exams,
    List<RevisionModel> revisions,
    List<StudySession> sessions,
  ) {
    final dayTasks = tasks
        .where((t) => t.dueDate != null && _isSameDay(t.dueDate!, selectedDate))
        .toList();
    final dayExams =
        exams.where((e) => _isSameDay(e.examDate, selectedDate)).toList();
    final dayRevisions = revisions
        .where((r) => _isSameDay(r.scheduledAt, selectedDate))
        .toList();
    final daySessions = sessions
        .where((s) => _isSameDay(s.startTime, selectedDate))
        .toList();

    final isEmpty = dayTasks.isEmpty &&
        dayExams.isEmpty &&
        dayRevisions.isEmpty &&
        daySessions.isEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Agenda • ${selectedDate.year}-${selectedDate.month.toString().padLeft(2, '0')}-${selectedDate.day.toString().padLeft(2, '0')}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          if (isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'Nothing scheduled for this day.\nTap + Plan Item to add a task, exam, or revision.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white54),
                ),
              ),
            )
          else ...[
            ...dayExams.map(
              (e) => _agendaTile(
                icon: Icons.school,
                color: AppTheme.alertRed,
                title: e.name,
                subtitle: 'Exam • ${e.subjectName ?? 'General'}',
              ),
            ),
            ...dayRevisions.map(
              (r) => _agendaTile(
                icon: Icons.history_edu,
                color: AppTheme.streakAmber,
                title: r.title,
                subtitle:
                    'Revision • ${r.isCompleted ? 'Completed' : 'Scheduled'}',
              ),
            ),
            ...dayTasks.map(
              (t) => _agendaTile(
                icon: t.isCompleted
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: AppTheme.focusPurple,
                title: t.title,
                subtitle:
                    'Task • ${t.priority}${t.isRecurring ? ' • ${t.recurrenceType}' : ''}',
              ),
            ),
            ...daySessions.map(
              (s) => _agendaTile(
                icon: Icons.timer,
                color: AppTheme.growthTeal,
                title: s.subjectName ?? 'Focus Session',
                subtitle: 'Study Session • ${s.durationMinutes} min',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _agendaTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
