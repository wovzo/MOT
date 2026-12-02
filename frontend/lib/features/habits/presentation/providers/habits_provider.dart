import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/habit_model.dart';
import '../../data/repositories/habit_repository.dart';

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository(ref.watch(networkClientProvider));
});

final habitsProvider = FutureProvider.autoDispose<List<Habit>>((ref) async {
  final repository = ref.watch(habitRepositoryProvider);
  return repository.getHabits();
});
