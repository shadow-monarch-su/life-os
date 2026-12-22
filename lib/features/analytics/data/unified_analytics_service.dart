import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/utils/local_date.dart';
import '../../tasks/domain/task_analytics_calculator.dart';
import '../../voice/domain/voice_stats_calculator.dart';

/// Cross-module Unified Analytics snapshot aggregating every built-in and
/// custom Life OS domain 100% offline.
class UnifiedAnalyticsSnapshot {
  const UnifiedAnalyticsSnapshot({
    required this.tasks,
    required this.voice,
    required this.activeGoalsCount,
    required this.averageGoalProgressPct,
    required this.activeHabitsCount,
    required this.habitLogsLast30Days,
    required this.channelsCount,
    required this.readyInContentLibrary,
    required this.publishedVideosCount,
    required this.promptsCount,
    required this.watchlistActiveCount,
    required this.watchlistCompletedCount,
    required this.customSectionsCount,
    required this.customRecordsCount,
    required this.totalFocusMinutes,
  });

  final TaskAnalyticsBundle tasks;
  final VoicePracticeAnalytics voice;
  final int activeGoalsCount;
  final double averageGoalProgressPct;
  final int activeHabitsCount;
  final int habitLogsLast30Days;
  final int channelsCount;
  final int readyInContentLibrary;
  final int publishedVideosCount;
  final int promptsCount;
  final int watchlistActiveCount;
  final int watchlistCompletedCount;
  final int customSectionsCount;
  final int customRecordsCount;
  final int totalFocusMinutes;
}

class UnifiedAnalyticsService {
  UnifiedAnalyticsService(this._db);

  final AppDatabase _db;

  Stream<UnifiedAnalyticsSnapshot> watchSnapshot(LocalDate today) {
    return watchTables(
      _db,
      [
        _db.taskInstances,
        _db.goals,
        _db.habits,
        _db.habitLogs,
        _db.channels,
        _db.contentScripts,
        _db.prompts,
        _db.watchlistItems,
        _db.voiceSessionItems,
        _db.customSections,
        _db.customRecords,
        _db.focusSessions,
      ],
      () => computeSnapshot(today),
    );
  }

  Future<UnifiedAnalyticsSnapshot> computeSnapshot(LocalDate today) async {
    final allTasks = await (_db.select(_db.taskInstances)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final tasksBundle = TaskAnalyticsCalculator.compute(
      allNonDeletedTasks: allTasks,
      today: today,
    );

    final voiceItems = await (_db.select(_db.voiceSessionItems)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final voiceAnalytics = VoiceStatsCalculator.compute(
      allItems: voiceItems,
      today: today,
    );

    final goals = await (_db.select(_db.goals)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
        .get();
    final avgGoal = goals.isEmpty
        ? 0.0
        : goals.fold<double>(0.0, (s, g) => s + g.cachedProgressPct) /
            goals.length;

    final habits = await (_db.select(_db.habits)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
        .get();
    final cutoff30 = today.addDays(-30).toIsoString();
    final recentHabitLogs = await (_db.select(_db.habitLogs)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.status.equals('completed') &
                t.localDate.isBiggerOrEqualValue(cutoff30),
          ))
        .get();

    final channels = await (_db.select(_db.channels)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
        .get();
    final scripts = await (_db.select(_db.contentScripts)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final readyLibrary = scripts
        .where(
          (s) =>
              s.scriptStatus == 'complete' &&
              s.videoStatus != 'published' &&
              s.archivedAt == null,
        )
        .length;
    final published = scripts
        .where((s) => s.videoStatus == 'published' || s.publishedAt != null)
        .length;

    final prompts = await (_db.select(_db.prompts)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
        .get();
    final watchItems = await (_db.select(_db.watchlistItems)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final watchActive = watchItems.where((w) => w.archivedAt == null).length;
    final watchDone = watchItems
        .where((w) => w.status == 'completed' || w.archivedAt != null)
        .length;

    final sections = await (_db.select(_db.customSections)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
        .get();
    final records = await (_db.select(_db.customRecords)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull()))
        .get();

    final focusRows = await (_db.select(_db.focusSessions)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final focusMin = focusRows.fold<int>(0, (s, f) => s + f.actualMinutes);

    return UnifiedAnalyticsSnapshot(
      tasks: tasksBundle,
      voice: voiceAnalytics,
      activeGoalsCount: goals.length,
      averageGoalProgressPct: avgGoal,
      activeHabitsCount: habits.length,
      habitLogsLast30Days: recentHabitLogs.length,
      channelsCount: channels.length,
      readyInContentLibrary: readyLibrary,
      publishedVideosCount: published,
      promptsCount: prompts.length,
      watchlistActiveCount: watchActive,
      watchlistCompletedCount: watchDone,
      customSectionsCount: sections.length,
      customRecordsCount: records.length,
      totalFocusMinutes: focusMin,
    );
  }
}
