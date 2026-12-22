import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/providers/core_providers.dart';
import '../../core/utils/local_date.dart';
import '../dashboard/data/dashboard_repository.dart';
import '../goals/data/goal_repository.dart';
import '../habits/data/habit_repository.dart';
import '../notes/data/note_repository.dart';
import '../tasks/data/task_repository.dart';
import '../tasks/domain/task_analytics_calculator.dart';

/// Current local calendar day provider (overridable cleanly in clock-advance
/// widget & integration tests).
final currentLocalDateProvider = Provider<LocalDate>((ref) => LocalDate.today());

final habitRepositoryProvider = Provider<HabitRepository>((ref) {
  return HabitRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final goalRepositoryProvider = Provider<GoalRepository>((ref) {
  return GoalRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
    ref.watch(habitRepositoryProvider),
    ref.watch(goalRepositoryProvider),
  );
});

final noteRepositoryProvider = Provider<NoteRepository>((ref) {
  return NoteRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(tagsServiceProvider),
    ref.watch(entityLinkServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
  );
});

// -----------------------------------------------------------------------------
// Live Reactive Streams for Phase 5 Modules
// -----------------------------------------------------------------------------

final todayOpenedProvider = StreamProvider<bool>((ref) {
  final today = ref.watch(currentLocalDateProvider);
  return ref.watch(taskRepositoryProvider).watchIsDayOpened(today);
});

final todayTasksProvider = StreamProvider<List<TaskWithDetails>>((ref) {
  final today = ref.watch(currentLocalDateProvider);
  return ref.watch(taskRepositoryProvider).watchTasksForDate(today);
});

final taskTemplatesProvider = StreamProvider<List<TaskTemplate>>((ref) {
  return ref.watch(taskRepositoryProvider).watchActiveTemplates();
});

final taskAnalyticsProvider = StreamProvider<TaskAnalyticsBundle>((ref) {
  final today = ref.watch(currentLocalDateProvider);
  return ref.watch(taskRepositoryProvider).watchAnalytics(today);
});

final activeGoalsProvider = StreamProvider<List<GoalDetails>>((ref) {
  return ref.watch(goalRepositoryProvider).watchGoals();
});

final activeHabitsProvider = StreamProvider<List<HabitWithStats>>((ref) {
  final today = ref.watch(currentLocalDateProvider);
  return ref.watch(habitRepositoryProvider).watchHabitsWithStats(today: today);
});

final recentNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref.watch(noteRepositoryProvider).watchNotes();
});

final dashboardWidgetsProvider = StreamProvider<List<DashboardWidget>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchWidgets();
});

final navigationPinsProvider = StreamProvider<List<NavigationPin>>((ref) {
  return ref.watch(dashboardRepositoryProvider).watchPins();
});
