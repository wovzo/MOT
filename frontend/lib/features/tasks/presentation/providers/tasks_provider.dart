import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/daily_task.dart';
import '../../data/repositories/task_repository.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(ref.watch(networkClientProvider));
});

final tasksProvider = FutureProvider.autoDispose<List<DailyTask>>((ref) async {
  final repository = ref.watch(taskRepositoryProvider);
  return repository.getTasks();
});
