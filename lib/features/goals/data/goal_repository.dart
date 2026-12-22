import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../domain/goal_progress_calculator.dart';

/// Enriched Goal aggregate including live milestones, measurements, and linked
/// task count.
class GoalDetails {
  const GoalDetails({
    required this.goal,
    required this.milestones,
    required this.measurements,
    required this.completedLinkedTasks,
    required this.totalLinkedTasks,
  });

  final Goal goal;
  final List<GoalMilestone> milestones;
  final List<GoalMeasurement> measurements;
  final int completedLinkedTasks;
  final int totalLinkedTasks;
}

/// Offline-first Drift repository for Goals, Milestones, and Measurements
/// supporting automatic reactive progress recalculation across all 4 methods.
class GoalRepository {
  GoalRepository(
    this._db,
    this._search,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  Future<Goal> createGoal({
    required String name,
    String description = '',
    LocalDate? startDate,
    LocalDate? targetDate,
    String priority = 'medium',
    String category = 'personal',
    GoalProgressMethod progressMethod = GoalProgressMethod.tasks,
    double startValue = 0,
    double targetValue = 100,
    double currentValue = 0,
    String unit = '',
    double manualProgressPct = 0,
    DateTime? now,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Goal name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final startStr = (startDate ?? LocalDate.fromDateTime(ts.toLocal())).toIsoString();
    final deviceId = await _db.getOrCreateDeviceId();

    final initialPct = GoalProgressCalculator.calculatePercent(
      method: progressMethod,
      startValue: startValue,
      currentValue: currentValue,
      targetValue: targetValue,
      manualProgressPct: manualProgressPct,
    );

    await _db.transaction(() async {
      await _db.into(_db.goals).insert(
            GoalsCompanion.insert(
              id: id,
              name: trimmed,
              description: Value(description.trim()),
              startDate: startStr,
              targetDate: Value(targetDate?.toIsoString()),
              priority: Value(priority),
              category: Value(category.trim()),
              status: Value(initialPct >= 100 ? 'completed' : 'active'),
              progressMethod: Value(progressMethod.dbValue),
              startValue: Value(startValue),
              targetValue: Value(targetValue),
              currentValue: Value(currentValue),
              unit: Value(unit.trim()),
              manualProgressPct: Value(manualProgressPct),
              cachedProgressPct: Value(initialPct),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _search.upsertDocument(
        entityType: 'goal',
        entityId: id,
        module: 'goals',
        category: category.trim(),
        itemDate: startStr,
        title: trimmed,
        body: description.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'goals',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'name': trimmed,
          'progress_method': progressMethod.dbValue,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'goals',
        action: ActivityAction.create,
        entityType: 'goal',
        entityId: id,
        summary: 'Created goal "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.goals)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Adds a weighted milestone and automatically recalculates Goal progress.
  Future<GoalMilestone> addMilestone({
    required String goalId,
    required String title,
    LocalDate? targetDate,
    double weight = 1.0,
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Milestone title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final existing = await (_db.select(_db.goalMilestones)
          ..where((t) => t.goalId.equals(goalId) & t.deletedAt.isNull()))
        .get();

    await _db.transaction(() async {
      await _db.into(_db.goalMilestones).insert(
            GoalMilestonesCompanion.insert(
              id: id,
              goalId: goalId,
              title: trimmed,
              targetDate: Value(targetDate?.toIsoString()),
              weight: Value(weight <= 0 ? 1.0 : weight),
              sortOrder: Value(existing.length),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'goal_milestones',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'goal_id': goalId, 'title': trimmed},
        now: ts,
      );
      await recalculateGoalProgress(goalId, now: ts);
    });

    return (_db.select(_db.goalMilestones)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> toggleMilestone({
    required String milestoneId,
    required bool isCompleted,
    DateTime? now,
  }) async {
    final existing = await (_db.select(_db.goalMilestones)
          ..where((t) => t.id.equals(milestoneId)))
        .getSingle();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.goalMilestones)
            ..where((t) => t.id.equals(milestoneId)))
          .write(
        GoalMilestonesCompanion(
          isCompleted: Value(isCompleted),
          completedAt: Value(isCompleted ? iso : null),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'goal_milestones',
        entityId: milestoneId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'is_completed': isCompleted},
        now: ts,
      );
      await recalculateGoalProgress(existing.goalId, now: ts);
    });
  }

  /// Logs a numeric measurement check-in and recalculates numeric Goal progress.
  Future<GoalMeasurement> recordMeasurement({
    required String goalId,
    required double value,
    LocalDate? recordedDate,
    String notes = '',
    DateTime? now,
  }) async {
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final dateStr =
        (recordedDate ?? LocalDate.fromDateTime(ts.toLocal())).toIsoString();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.goalMeasurements).insert(
            GoalMeasurementsCompanion.insert(
              id: id,
              goalId: goalId,
              recordedDate: dateStr,
              value: value,
              notes: Value(notes.trim()),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await (_db.update(_db.goals)..where((t) => t.id.equals(goalId))).write(
        GoalsCompanion(
          currentValue: Value(value),
          updatedAt: Value(iso),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'goal_measurements',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'goal_id': goalId,
          'recorded_date': dateStr,
          'value': value,
        },
        now: ts,
      );
      await recalculateGoalProgress(goalId, now: ts);
    });

    return (_db.select(_db.goalMeasurements)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Updates manual progress percentage (`0..100`) on a manual-mode Goal.
  Future<void> setManualProgress({
    required String goalId,
    required double progressPct,
    DateTime? now,
  }) async {
    final clamped = progressPct.clamp(0.0, 100.0);
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await (_db.update(_db.goals)..where((t) => t.id.equals(goalId))).write(
        GoalsCompanion(
          manualProgressPct: Value(clamped),
          updatedAt: Value(iso),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await recalculateGoalProgress(goalId, now: ts);
    });
  }

  /// Recomputes and persists `cachedProgressPct` and `status` based on the
  /// Goal's selected [GoalProgressMethod]. Called automatically whenever linked
  /// tasks, milestones, or measurements change.
  Future<double> recalculateGoalProgress(
    String goalId, {
    DateTime? now,
  }) async {
    final goal = await (_db.select(_db.goals)..where((t) => t.id.equals(goalId)))
        .getSingleOrNull();
    if (goal == null || goal.deletedAt != null) return 0.0;

    final method = GoalProgressMethod.fromString(goal.progressMethod);
    final linkedTasks = await (_db.select(_db.taskInstances)
          ..where((t) => t.linkedGoalId.equals(goalId) & t.deletedAt.isNull()))
        .get();
    final milestones = await (_db.select(_db.goalMilestones)
          ..where((t) => t.goalId.equals(goalId) & t.deletedAt.isNull()))
        .get();

    final completedTasks = linkedTasks.where((t) => t.isCompleted).length;
    final totalMilestoneWeight =
        milestones.fold<double>(0.0, (sum, m) => sum + m.weight);
    final completedMilestoneWeight = milestones
        .where((m) => m.isCompleted)
        .fold<double>(0.0, (sum, m) => sum + m.weight);

    final pct = GoalProgressCalculator.calculatePercent(
      method: method,
      completedTasks: completedTasks,
      totalTasks: linkedTasks.length,
      completedMilestoneWeight: completedMilestoneWeight,
      totalMilestoneWeight: totalMilestoneWeight,
      startValue: goal.startValue,
      currentValue: goal.currentValue,
      targetValue: goal.targetValue,
      manualProgressPct: goal.manualProgressPct,
    );

    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = goal.syncVersion + 1;
    final nextStatus = pct >= 100.0 ? 'completed' : 'active';

    await (_db.update(_db.goals)..where((t) => t.id.equals(goalId))).write(
      GoalsCompanion(
        cachedProgressPct: Value(pct),
        status: Value(nextStatus),
        updatedAt: Value(iso),
        syncVersion: Value(nextVersion),
        lastModifiedBy: Value(deviceId),
      ),
    );
    await _syncJournal.recordMutation(
      tableName: 'goals',
      entityId: goalId,
      op: SyncOp.upsert,
      baseVersion: goal.syncVersion,
      newVersion: nextVersion,
      changedFields: {'cached_progress_pct': pct, 'status': nextStatus},
      now: ts,
    );
    await _activityLog.record(
      module: 'goals',
      action: ActivityAction.updateGoal,
      entityType: 'goal',
      entityId: goalId,
      summary: 'Updated goal "${goal.name}" progress to ${pct.round()}%',
      now: ts,
    );
    return pct;
  }

  Future<void> archiveGoal(String goalId, {bool archive = true}) async {
    final existing = await (_db.select(_db.goals)
          ..where((t) => t.id.equals(goalId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.goals)..where((t) => t.id.equals(goalId))).write(
        GoalsCompanion(
          archivedAt: Value(archive ? nowIso : null),
          updatedAt: Value(nowIso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'goal',
        entityId: goalId,
        isArchived: archive,
      );
      await _syncJournal.recordMutation(
        tableName: 'goals',
        entityId: goalId,
        op: archive ? SyncOp.archive : SyncOp.restore,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'archived_at': archive ? nowIso : null},
      );
    });
  }

  Future<void> moveToTrash(String goalId) async {
    final existing = await (_db.select(_db.goals)
          ..where((t) => t.id.equals(goalId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.goals)..where((t) => t.id.equals(goalId))).write(
        GoalsCompanion(
          deletedAt: Value(nowIso),
          updatedAt: Value(nowIso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.removeDocument(entityType: 'goal', entityId: goalId);
      await _syncJournal.recordMutation(
        tableName: 'goals',
        entityId: goalId,
        op: SyncOp.softDelete,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'deleted_at': nowIso},
      );
      await _activityLog.record(
        module: 'goals',
        action: ActivityAction.delete,
        entityType: 'goal',
        entityId: goalId,
        summary: 'Moved goal "${existing.name}" to Trash',
      );
    });
  }

  Stream<List<GoalDetails>> watchGoals({bool archivedOnly = false}) {
    return watchTables(
      _db,
      [_db.goals, _db.goalMilestones, _db.goalMeasurements, _db.taskInstances],
      () async {
      final goalsList = await (_db.select(_db.goals)
            ..where(
              (t) =>
                  t.deletedAt.isNull() &
                  (archivedOnly
                      ? t.archivedAt.isNotNull()
                      : t.archivedAt.isNull()),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();

      if (goalsList.isEmpty) return const <GoalDetails>[];

      final allMilestones = await (_db.select(_db.goalMilestones)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
      final allMeasurements = await (_db.select(_db.goalMeasurements)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.recordedDate)]))
          .get();
      final linkedTasks = await (_db.select(_db.taskInstances)
            ..where(
              (t) => t.linkedGoalId.isNotNull() & t.deletedAt.isNull(),
            ))
          .get();

      return goalsList.map((goal) {
        final ms = allMilestones.where((m) => m.goalId == goal.id).toList();
        final meas = allMeasurements.where((m) => m.goalId == goal.id).toList();
        final tasks =
            linkedTasks.where((t) => t.linkedGoalId == goal.id).toList();
        return GoalDetails(
          goal: goal,
          milestones: ms,
          measurements: meas,
          completedLinkedTasks: tasks.where((t) => t.isCompleted).length,
          totalLinkedTasks: tasks.length,
        );
      }).toList();
    });
  }

  Future<List<Goal>> listActiveGoals() {
    return (_db.select(_db.goals)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();
  }
}
