import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../timer/data/models/study_session_model.dart';
import '../../../timer/data/repositories/study_session_repository.dart';
import '../../data/models/analytics_summary.dart';
import '../../data/models/daily_analytics.dart';
import '../../data/repositories/analytics_repository.dart';

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  return AnalyticsRepository(ref.watch(networkClientProvider));
});

final analyticsRangeDaysProvider = StateProvider<int>((ref) => 7);

final analyticsSummaryProvider =
    FutureProvider.autoDispose<FocusAnalyticsSummary>((ref) async {
  return ref.watch(analyticsRepositoryProvider).getSummary();
});

final dailyAnalyticsProvider =
    FutureProvider.autoDispose<DailyAnalytics>((ref) async {
  final days = ref.watch(analyticsRangeDaysProvider);
  final endDate = DateTime.now();
  final startDate = endDate.subtract(Duration(days: days - 1));
  return ref
      .watch(analyticsRepositoryProvider)
      .getDaily(startDate: startDate, endDate: endDate);
});

final weeklyAnalyticsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  return ref.watch(analyticsRepositoryProvider).getWeekly(weeks: 4);
});

final analyticsSubjectTotalsProvider =
    FutureProvider.autoDispose<List<SubjectStudyTotal>>((ref) async {
  final repo = StudySessionRepository(ref.watch(networkClientProvider));
  return repo.getSubjectTotals();
});
