import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../domain/habit_recurrence.dart';
import '../domain/habit_stats_calculator.dart';

/// Combined Habit + live computed analytics view model.
class HabitWithStats {
  const HabitWithStats({
    required this.habit,
    required this.analytics,
  });

  final Habit habit;
  final HabitAnalytics analytics;
}

/// Offline-first Drift repository for Habits & Habit Logs (Section 5D).
///
/// Guarantees zero duplicate daily logs via `UNIQUE(habitId, localDate)` upsert
/// even when triggered automatically from linked recurring tasks.
class HabitRepository {
  HabitRepository(
    this._db,
    this._search,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  Future<Habit> createHabit({
    required String name,
    String description = '',
    String category = 'personal',
    RecurrenceRule recurrence = const RecurrenceRule(),
    RestDaysConfig restDays = const RestDaysConfig(),
    String colorToken = 'accent',
    String iconName = 'activity',
    String? linkedGoalId,
    DateTime? now,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Habit name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.habits).insert(
            HabitsCompanion.insert(
              id: id,
              name: trimmed,
              description: Value(description.trim()),
              category: Value(category.trim()),
              recurrenceJson: Value(recurrence.toJsonString()),
              restDaysJson: Value(restDays.toJsonString()),
              colorToken: Value(colorToken),
              iconName: Value(iconName),
              linkedGoalId: Value(linkedGoalId),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _search.upsertDocument(
        entityType: 'habit',
        entityId: id,
        module: 'habits',
        category: category.trim(),
        itemDate: LocalDate.fromDateTime(ts.toLocal()).toIsoString(),
        title: trimmed,
        body: description.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'habits',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'category': category.trim()},
        now: ts,
      );
      await _activityLog.record(
        module: 'habits',
        action: ActivityAction.create,
        entityType: 'habit',
        entityId: id,
        summary: 'Created habit "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.habits)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Records or updates a habit entry for [localDate] idempotently without ever
  /// creating duplicate rows for the same `(habitId, localDate)`.
  Future<HabitLog> upsertLog({
    required String habitId,
    required LocalDate localDate,
    String status = 'completed',
    String? sourceTaskInstanceId,
    String notes = '',
    DateTime? now,
  }) async {
    final dateStr = localDate.toIsoString();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final existing = await (_db.select(_db.habitLogs)
          ..where(
            (t) => t.habitId.equals(habitId) & t.localDate.equals(dateStr),
          ))
        .getSingleOrNull();

    if (existing != null) {
      final nextVersion = existing.syncVersion + 1;
      await _db.transaction(() async {
        await (_db.update(_db.habitLogs)
              ..where((t) => t.id.equals(existing.id)))
            .write(
          HabitLogsCompanion(
            status: Value(status),
            sourceTaskInstanceId: Value(
              sourceTaskInstanceId ?? existing.sourceTaskInstanceId,
            ),
            notes: Value(notes.isEmpty ? existing.notes : notes),
            deletedAt: const Value(null),
            updatedAt: Value(iso),
            syncVersion: Value(nextVersion),
            lastModifiedBy: Value(deviceId),
          ),
        );
        await _syncJournal.recordMutation(
          tableName: 'habit_logs',
          entityId: existing.id,
          op: SyncOp.upsert,
          baseVersion: existing.syncVersion,
          newVersion: nextVersion,
          changedFields: {'status': status, 'local_date': dateStr},
          now: ts,
        );
      });
      return (_db.select(_db.habitLogs)..where((t) => t.id.equals(existing.id)))
          .getSingle();
    }

    final id = IdGenerator.nextId();
    await _db.transaction(() async {
      await _db.into(_db.habitLogs).insert(
            HabitLogsCompanion.insert(
              id: id,
              habitId: habitId,
              localDate: dateStr,
              status: Value(status),
              sourceTaskInstanceId: Value(sourceTaskInstanceId),
              notes: Value(notes),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'habit_logs',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'habit_id': habitId,
          'local_date': dateStr,
          'status': status,
          'source_task_instance_id': sourceTaskInstanceId,
        },
        now: ts,
      );
    });

    return (_db.select(_db.habitLogs)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Toggles today's habit completion directly from the Habits UI.
  Future<void> toggleHabitCompletion({
    required String habitId,
    required LocalDate localDate,
    DateTime? now,
  }) async {
    final dateStr = localDate.toIsoString();
    final existing = await (_db.select(_db.habitLogs)
          ..where(
            (t) =>
                t.habitId.equals(habitId) &
                t.localDate.equals(dateStr) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();

    if (existing != null && existing.status == 'completed') {
      await (_db.delete(_db.habitLogs)..where((t) => t.id.equals(existing.id)))
          .go();
      await _syncJournal.recordMutation(
        tableName: 'habit_logs',
        entityId: existing.id,
        op: SyncOp.purge,
        changedFields: {'removed': true},
        now: now,
      );
    } else {
      await upsertLog(
        habitId: habitId,
        localDate: localDate,
        status: 'completed',
        now: now,
      );
    }
  }

  /// Marks a specific date as a non-streak-breaking rest day for a habit.
  Future<void> markRestDay({
    required String habitId,
    required LocalDate localDate,
    DateTime? now,
  }) {
    return upsertLog(
      habitId: habitId,
      localDate: localDate,
      status: 'rest',
      now: now,
    );
  }

  /// Synchronizes habit history automatically when a linked recurring task is
  /// completed or reopened without duplicating completions.
  Future<void> syncFromLinkedTask({
    required String habitId,
    required LocalDate localDate,
    required String taskInstanceId,
    required bool isCompleted,
    DateTime? now,
  }) async {
    if (isCompleted) {
      await upsertLog(
        habitId: habitId,
        localDate: localDate,
        status: 'completed',
        sourceTaskInstanceId: taskInstanceId,
        now: now,
      );
      return;
    }

    // Reopening a linked task removes the completion ONLY if it was authored by
    // that exact task instance (preserves manual habit logs).
    final dateStr = localDate.toIsoString();
    final existing = await (_db.select(_db.habitLogs)
          ..where(
            (t) =>
                t.habitId.equals(habitId) &
                t.localDate.equals(dateStr) &
                t.sourceTaskInstanceId.equals(taskInstanceId),
          ))
        .getSingleOrNull();
    if (existing != null) {
      await (_db.delete(_db.habitLogs)..where((t) => t.id.equals(existing.id)))
          .go();
      await _syncJournal.recordMutation(
        tableName: 'habit_logs',
        entityId: existing.id,
        op: SyncOp.purge,
        changedFields: {'reverted_by_task': taskInstanceId},
        now: now,
      );
    }
  }

  Future<void> archiveHabit(String habitId, {bool archive = true}) async {
    final existing = await (_db.select(_db.habits)
          ..where((t) => t.id.equals(habitId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.habits)..where((t) => t.id.equals(habitId))).write(
        HabitsCompanion(
          archivedAt: Value(archive ? nowIso : null),
          updatedAt: Value(nowIso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'habit',
        entityId: habitId,
        isArchived: archive,
      );
      await _syncJournal.recordMutation(
        tableName: 'habits',
        entityId: habitId,
        op: archive ? SyncOp.archive : SyncOp.restore,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'archived_at': archive ? nowIso : null},
      );
      await _activityLog.record(
        module: 'habits',
        action: archive ? ActivityAction.archive : ActivityAction.restore,
        entityType: 'habit',
        entityId: habitId,
        summary: '${archive ? 'Archived' : 'Restored'} habit "${existing.name}"',
      );
    });
  }

  Future<void> moveToTrash(String habitId) async {
    final existing = await (_db.select(_db.habits)
          ..where((t) => t.id.equals(habitId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.habits)..where((t) => t.id.equals(habitId))).write(
        HabitsCompanion(
          deletedAt: Value(nowIso),
          updatedAt: Value(nowIso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.removeDocument(entityType: 'habit', entityId: habitId);
      await _syncJournal.recordMutation(
        tableName: 'habits',
        entityId: habitId,
        op: SyncOp.softDelete,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'deleted_at': nowIso},
      );
      await _activityLog.record(
        module: 'habits',
        action: ActivityAction.delete,
        entityType: 'habit',
        entityId: habitId,
        summary: 'Moved habit "${existing.name}" to Trash',
      );
    });
  }

  /// Watches all active (or archived) habits paired with live computed stats.
  Stream<List<HabitWithStats>> watchHabitsWithStats({
    required LocalDate today,
    bool archivedOnly = false,
  }) {
    final habitsQuery = _db.select(_db.habits)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            (archivedOnly ? t.archivedAt.isNotNull() : t.archivedAt.isNull()),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);

    // Re-emit whenever either `habits` or `habit_logs` changes.
    return watchTables(
      _db,
      [_db.habits, _db.habitLogs],
      () async {
      final habits = await habitsQuery.get();
      if (habits.isEmpty) return const <HabitWithStats>[];
      final logs = await (_db.select(_db.habitLogs)
            ..where((t) => t.deletedAt.isNull()))
          .get();

      final logsByHabit = <String, Map<String, String>>{};
      for (final log in logs) {
        logsByHabit.putIfAbsent(log.habitId, () => {})[log.localDate] =
            log.status;
      }

      return habits.map((habit) {
        final createdDt =
            DateTime.tryParse(habit.createdAt)?.toLocal() ?? DateTime.now();
        final analytics = HabitStatsCalculator.compute(
          recurrence: RecurrenceRule.fromJsonString(habit.recurrenceJson),
          restDays: RestDaysConfig.fromJsonString(habit.restDaysJson),
          createdDate: LocalDate.fromDateTime(createdDt),
          today: today,
          statusByDate: logsByHabit[habit.id] ?? const {},
        );
        return HabitWithStats(habit: habit, analytics: analytics);
      }).toList();
    });
  }

  Future<List<Habit>> listActiveHabits() {
    return (_db.select(_db.habits)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }
}
