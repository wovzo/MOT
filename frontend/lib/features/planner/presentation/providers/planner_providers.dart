import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/revision_model.dart';
import '../../data/models/syllabus_model.dart';
import '../../data/planner_local_store.dart';
import '../../data/repositories/planner_repositories.dart';

enum PlannerCalendarMode { daily, weekly, monthly }

final plannerLocalStoreProvider = Provider<PlannerLocalStore>((ref) {
  return PlannerLocalStore();
});

final examRepositoryProvider = Provider<ExamRepository>((ref) {
  return ExamRepository(
    ref.watch(networkClientProvider),
    ref.watch(plannerLocalStoreProvider),
  );
});

final syllabusRepositoryProvider = Provider<SyllabusRepository>((ref) {
  return SyllabusRepository(
    ref.watch(networkClientProvider),
    ref.watch(plannerLocalStoreProvider),
  );
});

final revisionRepositoryProvider = Provider<RevisionRepository>((ref) {
  return RevisionRepository(
    ref.watch(networkClientProvider),
    ref.watch(plannerLocalStoreProvider),
  );
});

final examsProvider = FutureProvider.autoDispose<List<ExamModel>>((ref) async {
  return ref.watch(examRepositoryProvider).getExams();
});

final subjectSyllabusProvider =
    FutureProvider.autoDispose.family<SubjectSyllabusModel, String>(
  (ref, subjectId) async {
    return ref.watch(syllabusRepositoryProvider).getSubjectSyllabus(subjectId);
  },
);

final revisionsProvider =
    FutureProvider.autoDispose<List<RevisionModel>>((ref) async {
  return ref.watch(revisionRepositoryProvider).getRevisions();
});

final plannerSelectedDateProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
});

final plannerCalendarModeProvider =
    StateProvider<PlannerCalendarMode>((ref) => PlannerCalendarMode.daily);
