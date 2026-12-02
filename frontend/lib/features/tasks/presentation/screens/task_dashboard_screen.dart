import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/daily_task.dart';
import '../providers/tasks_provider.dart';
import '../../../dashboard/presentation/providers/dashboard_provider.dart';
import '../../../subjects/presentation/providers/subjects_provider.dart';

class TaskDashboardScreen extends ConsumerStatefulWidget {
  const TaskDashboardScreen({super.key});

  @override
  ConsumerState<TaskDashboardScreen> createState() => _TaskDashboardScreenState();
}

class _TaskDashboardScreenState extends ConsumerState<TaskDashboardScreen> {
  String _statusFilter = 'All';
  String _priorityFilter = 'All';

  void _showTaskSheet({DailyTask? task}) {
    final isEditing = task != null;
    final titleController = TextEditingController(text: task?.title ?? '');
    final descController = TextEditingController(text: task?.description ?? '');
    String priority = task?.priority ?? 'Medium';
    String recurrence = task?.recurrenceType ?? 'None';
    String? subjectId = task?.subjectId;
    DateTime? dueDate = task?.dueDate;
    final subjects = ref.read(subjectsProvider).valueOrNull ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1A38),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            left: 20,
            right: 20,
            top: 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEditing ? 'Edit Task' : 'Add New Task',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: titleController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Task Title',
                    labelStyle: const TextStyle(color: Colors.white54),
                    enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Colors.white24),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Color(0xFF6C5CE7)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Description (Optional)',
                    labelStyle: const TextStyle(color: Colors.white54),
                    enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Colors.white24),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Color(0xFF6C5CE7)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: priority,
                        dropdownColor: const Color(0xFF1E1A38),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Priority',
                          labelStyle: TextStyle(color: Colors.white54),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                        items: ['Low', 'Medium', 'High']
                            .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                            .toList(),
                        onChanged: (v) => setSheetState(() => priority = v ?? 'Medium'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: recurrence,
                        dropdownColor: const Color(0xFF1E1A38),
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          labelText: 'Repeat',
                          labelStyle: TextStyle(color: Colors.white54),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: Colors.white24),
                          ),
                        ),
                        items: ['None', 'Daily', 'Weekly', 'Monthly']
                            .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                            .toList(),
                        onChanged: (v) => setSheetState(() => recurrence = v ?? 'None'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (subjects.isNotEmpty) ...[
                  DropdownButtonFormField<String?>(
                    initialValue: subjects.any((s) => s.id == subjectId) ? subjectId : null,
                    dropdownColor: const Color(0xFF1E1A38),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Subject (Optional)',
                      labelStyle: TextStyle(color: Colors.white54),
                      enabledBorder: OutlineInputBorder(
                        borderSide: BorderSide(color: Colors.white24),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('None')),
                      ...subjects.map((s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name))),
                    ],
                    onChanged: (v) => setSheetState(() => subjectId = v),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton.icon(
                  icon: const Icon(Icons.event, color: Color(0xFF00D9C0)),
                  label: Text(
                    dueDate == null
                        ? 'Set Due Date (Optional)'
                        : 'Due: ${dueDate!.year}-${dueDate!.month.toString().padLeft(2, '0')}-${dueDate!.day.toString().padLeft(2, '0')}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dueDate ?? DateTime.now(),
                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                    );
                    if (picked != null) {
                      setSheetState(() {
                        dueDate = DateTime(picked.year, picked.month, picked.day, 18, 0);
                      });
                    }
                  },
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    final title = titleController.text.trim();
                    if (title.isEmpty) return;
                    Navigator.pop(ctx);

                    try {
                      final repo = ref.read(taskRepositoryProvider);
                      if (isEditing) {
                        await repo.updateTask(
                          task.id,
                          title,
                          descController.text.trim(),
                          subjectId: subjectId,
                          priority: priority,
                          dueDate: dueDate,
                          recurrenceType: recurrence,
                        );
                      } else {
                        await repo.createTask(
                          title,
                          descController.text.trim(),
                          subjectId: subjectId,
                          priority: priority,
                          dueDate: dueDate,
                          recurrenceType: recurrence,
                        );
                      }
                  ref.invalidate(tasksProvider);
                  ref.invalidate(dashboardSummaryProvider);
                } catch (e) {
                  if (mounted) {
                    final message = e.toString().replaceFirst('Exception: ', '');
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to save task: $message')),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6C5CE7),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                isEditing ? 'Update Task' : 'Save Task',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        ),
      ),
      ),
    );
  }

  void _confirmDelete(DailyTask task) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E1A38),
        title: const Text('Delete Task', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          'Are you sure you want to delete "${task.title}"?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                final repo = ref.read(taskRepositoryProvider);
                await repo.deleteTask(task.id);
                ref.invalidate(tasksProvider);
                ref.invalidate(dashboardSummaryProvider);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Task deleted.')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  final message = e.toString().replaceFirst('Exception: ', '');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to delete task: $message')),
                  );
                }
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF121026),
      appBar: AppBar(
        title: const Text('My Daily Tasks', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: () => ref.refresh(tasksProvider),
          )
        ],
      ),
      body: tasksAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Color(0xFF6C5CE7)),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
                const SizedBox(height: 16),
                Text(
                  'Failed to load tasks',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 8),
                Text(
                  err.toString().replaceFirst('Exception: ', ''),
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.refresh(tasksProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6C5CE7)),
                ),
              ],
            ),
          ),
        ),
        data: (allTasks) {
          final tasks = allTasks.where((t) {
            if (_statusFilter == 'Pending' && t.isCompleted) return false;
            if (_statusFilter == 'Completed' && !t.isCompleted) return false;
            if (_statusFilter == 'Overdue' && !t.isOverdue) return false;
            if (_priorityFilter != 'All' && t.priority != _priorityFilter) {
              return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    ...['All', 'Pending', 'Completed', 'Overdue'].map((s) {
                      final selected = _statusFilter == s;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(s),
                          selected: selected,
                          selectedColor: const Color(0xFF6C5CE7),
                          backgroundColor: const Color(0xFF1E1A38),
                          labelStyle: TextStyle(
                            color: selected ? Colors.white : Colors.white70,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _statusFilter = s),
                        ),
                      );
                    }),
                    const SizedBox(width: 8),
                    ...['All', 'High', 'Medium', 'Low'].map((p) {
                      final selected = _priorityFilter == p;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(p == 'All' ? 'Any Priority' : p),
                          selected: selected,
                          selectedColor: const Color(0xFF00D9C0),
                          backgroundColor: const Color(0xFF1E1A38),
                          labelStyle: TextStyle(
                            color: selected ? Colors.black : Colors.white70,
                            fontSize: 12,
                          ),
                          onSelected: (_) => setState(() => _priorityFilter = p),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              Expanded(
                child: tasks.isEmpty
                    ? const Center(
                        child: Text(
                          'No tasks match the current filter.',
                          style: TextStyle(color: Colors.white54, fontSize: 16),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () async => ref.refresh(tasksProvider.future),
                        child: ListView.builder(
                          itemCount: tasks.length,
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                return Dismissible(
                  key: Key(task.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    color: Colors.redAccent.withOpacity(0.8),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (dir) async {
                    _confirmDelete(task);
                    return false;
                  },
                  child: Card(
                    color: Colors.white.withOpacity(0.05),
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: Checkbox(
                        value: task.isCompleted,
                        activeColor: const Color(0xFF00D9C0),
                        checkColor: Colors.black,
                        side: const BorderSide(color: Colors.white38),
                        onChanged: (val) async {
                          try {
                            final repo = ref.read(taskRepositoryProvider);
                            await repo.toggleTask(task.id);
                            ref.invalidate(tasksProvider);
                            ref.invalidate(dashboardSummaryProvider);
                          } catch (e) {
                            if (mounted) {
                              final message = e.toString().replaceFirst('Exception: ', '');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Failed to update task: $message')),
                              );
                            }
                          }
                        },
                      ),
                      title: Text(
                        task.title,
                        style: TextStyle(
                          color: task.isCompleted ? Colors.white38 : Colors.white,
                          fontWeight: FontWeight.w600,
                          decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      subtitle: task.description != null && task.description!.isNotEmpty
                          ? Text(
                              task.description!,
                              style: TextStyle(
                                color: task.isCompleted ? Colors.white24 : Colors.white54,
                                fontSize: 13,
                              ),
                            )
                          : null,
                      trailing: PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, color: Colors.white54),
                        color: const Color(0xFF1E1A38),
                        onSelected: (action) {
                          if (action == 'edit') {
                            _showTaskSheet(task: task);
                          } else if (action == 'delete') {
                            _confirmDelete(task);
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit, color: Colors.white70, size: 18),
                                SizedBox(width: 8),
                                Text('Edit', style: TextStyle(color: Colors.white)),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.redAccent, size: 18),
                                SizedBox(width: 8),
                                Text('Delete', style: TextStyle(color: Colors.redAccent)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            ),
          ),
        ],
      );
    },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showTaskSheet(),
        backgroundColor: const Color(0xFF6C5CE7),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
