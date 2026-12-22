import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../../goals/data/goal_repository.dart';
import '../../habits/data/habit_repository.dart';
import '../../habits/domain/habit_recurrence.dart';
import '../domain/task_analytics_calculator.dart';

/// Thrown when a user tries to complete a parent task while one or more
/// required subtasks remain incomplete (Section 5B).
class RequiredSubtasksIncompleteException implements Exception {
  const RequiredSubtasksIncompleteException(this.remainingCount);
  final int remainingCount;

  @override
  String toString() =>
      'Complete $remainingCount required subtask(s) before completing this task.';
}

/// Blueprint for default subtasks stored on a recurring [TaskTemplate].
class SubtaskDraft {
  const SubtaskDraft({
    required this.title,
    this.isRequired = true,
  });

  factory SubtaskDraft.fromJson(Map<String, dynamic> map) => SubtaskDraft(
        title: (map['title'] as String? ?? '').trim(),
        isRequired: map['is_required'] as bool? ?? true,
      );

  final String title;
  final bool isRequired;

  Map<String, dynamic> toJson() => {
        'title': title.trim(),
        'is_required': isRequired,
      };
}

/// Task instance bundled with its live subtasks and postponement count.
class TaskWithDetails {
  const TaskWithDetails({
    required this.task,
    required this.subtasks,
    required this.postponements,
  });

  final TaskInstance task;
  final List<TaskSubtask> subtasks;
  final List<TaskPostponement> postponements;

  bool get isCarriedOver =>
      !task.isRecurring &&
      task.currentDisplayDate.compareTo(task.originalDueDate) > 0;

  int get incompleteRequiredSubtasks =>
      subtasks.where((s) => s.isRequired && !s.isCompleted).length;
}

/// Summary of what opening Today generated and carried forward.
class OpenDayResult {
  const OpenDayResult({
    required this.localDate,
    required this.newlyGeneratedRecurring,
    required this.carriedOverManual,
    required this.wasAlreadyOpened,
  });

  final LocalDate localDate;
  final int newlyGeneratedRecurring;
  final int carriedOverManual;
  final bool wasAlreadyOpened;
}

/// Offline-first repository for Tasks, Today activation, recurring templates,
/// manual carry-forward with postponement history, required subtasks, linked
/// Habit/Goal updates, and Focus Sessions (Section 5A–B).
class TaskRepository {
  TaskRepository(
    this._db,
    this._search,
    this._syncJournal,
    this._activityLog,
    this._habits,
    this._goals,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;
  final HabitRepository _habits;
  final GoalRepository _goals;

  // ---------------------------------------------------------------------------
  // Today Activation (Empty Until Opened)
  // ---------------------------------------------------------------------------

  Stream<bool> watchIsDayOpened(LocalDate localDate) {
    final iso = localDate.toIsoString();
    return (_db.select(_db.dayActivations)
          ..where((t) => t.localDate.equals(iso)))
        .watchSingleOrNull()
        .map((row) => row != null);
  }

  Future<bool> isDayOpened(LocalDate localDate) async {
    final iso = localDate.toIsoString();
    final row = await (_db.select(_db.dayActivations)
          ..where((t) => t.localDate.equals(iso)))
        .getSingleOrNull();
    return row != null;
  }

  /// Opens [localDate] idempotently:
  /// 1. Marks `day_activations(localDate)` opened.
  /// 2. Spawns daily instances for every active recurring template scheduled on
  ///    [localDate] (skipping duplicates via partial unique key).
  /// 3. Leaves missed past recurring tasks untouched in their original day's
  ///    history (NEVER carries them forward).
  /// 4. Automatically carries forward incomplete manual one-time tasks from
  ///    earlier days while preserving `originalDueDate` and appending a
  ///    `task_postponements` record.
  Future<OpenDayResult> openDay(LocalDate localDate, {DateTime? now}) async {
    final dateStr = localDate.toIsoString();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final alreadyOpened = await isDayOpened(localDate);
    var generatedCount = 0;
    var carriedCount = 0;

    await _db.transaction(() async {
      if (!alreadyOpened) {
        await _db.into(_db.dayActivations).insert(
              DayActivationsCompanion.insert(
                localDate: dateStr,
                openedAt: iso,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      // 1. Spawn missing recurring task instances for `localDate`
      final activeTemplates = await (_db.select(_db.taskTemplates)
            ..where(
              (t) =>
                  t.isActive.equals(true) &
                  t.deletedAt.isNull() &
                  t.archivedAt.isNull(),
            ))
          .get();

      for (final tpl in activeTemplates) {
        final rule = RecurrenceRule.fromJsonString(tpl.recurrenceJson);
        final effectiveFrom = LocalDate.parse(tpl.effectiveFromDate);
        if (!rule.occursOn(localDate, effectiveFromDate: effectiveFrom)) {
          continue;
        }

        final existing = await (_db.select(_db.taskInstances)
              ..where(
                (t) =>
                    t.templateId.equals(tpl.id) &
                    t.originalDueDate.equals(dateStr) &
                    t.deletedAt.isNull(),
              ))
            .getSingleOrNull();
        if (existing != null) continue;

        final instanceId = IdGenerator.nextId();
        await _db.into(_db.taskInstances).insert(
              TaskInstancesCompanion.insert(
                id: instanceId,
                templateId: Value(tpl.id),
                isRecurring: const Value(true),
                title: tpl.title,
                description: Value(tpl.description),
                priority: Value(tpl.priority),
                category: Value(tpl.category),
                originalDueDate: dateStr,
                currentDisplayDate: dateStr,
                linkedHabitId: Value(tpl.linkedHabitId),
                linkedGoalId: Value(tpl.linkedGoalId),
                createdAt: iso,
                updatedAt: iso,
                lastModifiedBy: Value(deviceId),
              ),
            );

        // Instantiate template default subtasks
        final drafts = _parseSubtaskDrafts(tpl.defaultSubtasksJson);
        for (var i = 0; i < drafts.length; i++) {
          final draft = drafts[i];
          if (draft.title.isEmpty) continue;
          await _db.into(_db.taskSubtasks).insert(
                TaskSubtasksCompanion.insert(
                  id: IdGenerator.nextId(),
                  taskInstanceId: instanceId,
                  title: draft.title,
                  isRequired: Value(draft.isRequired),
                  sortOrder: Value(i),
                  createdAt: iso,
                  updatedAt: iso,
                  lastModifiedBy: Value(deviceId),
                ),
              );
        }

        await _search.upsertDocument(
          entityType: 'task_instance',
          entityId: instanceId,
          module: 'tasks',
          category: tpl.category,
          itemDate: dateStr,
          title: tpl.title,
          body: tpl.description,
        );
        await _syncJournal.recordMutation(
          tableName: 'task_instances',
          entityId: instanceId,
          op: SyncOp.upsert,
          changedFields: {
            'template_id': tpl.id,
            'is_recurring': true,
            'title': tpl.title,
            'original_due_date': dateStr,
          },
          now: ts,
        );
        if (tpl.linkedGoalId != null) {
          await _goals.recalculateGoalProgress(tpl.linkedGoalId!, now: ts);
        }
        generatedCount += 1;
      }

      // 2. Carry forward incomplete manual one-time tasks from earlier days
      final overdueManual = await (_db.select(_db.taskInstances)
            ..where(
              (t) =>
                  t.isRecurring.equals(false) &
                  t.isCompleted.equals(false) &
                  t.deletedAt.isNull() &
                  t.archivedAt.isNull() &
                  t.currentDisplayDate.isSmallerThanValue(dateStr),
            ))
          .get();

      for (final manualTask in overdueManual) {
        final previousDate = manualTask.currentDisplayDate;
        final nextVersion = manualTask.syncVersion + 1;

        await (_db.update(_db.taskInstances)
              ..where((t) => t.id.equals(manualTask.id)))
            .write(
          TaskInstancesCompanion(
            currentDisplayDate: Value(dateStr),
            updatedAt: Value(iso),
            syncVersion: Value(nextVersion),
            lastModifiedBy: Value(deviceId),
          ),
        );

        final postponementId = IdGenerator.nextId();
        await _db.into(_db.taskPostponements).insert(
              TaskPostponementsCompanion.insert(
                id: postponementId,
                taskInstanceId: manualTask.id,
                fromDate: previousDate,
                toDate: dateStr,
                reason: const Value('auto_carryover'),
                recordedAt: iso,
                createdAt: iso,
                updatedAt: iso,
                lastModifiedBy: Value(deviceId),
              ),
            );

        await _syncJournal.recordMutation(
          tableName: 'task_instances',
          entityId: manualTask.id,
          op: SyncOp.upsert,
          baseVersion: manualTask.syncVersion,
          newVersion: nextVersion,
          changedFields: {
            'current_display_date': dateStr,
            'carried_from': previousDate,
          },
          now: ts,
        );
        carriedCount += 1;
      }
    });

    return OpenDayResult(
      localDate: localDate,
      newlyGeneratedRecurring: generatedCount,
      carriedOverManual: carriedCount,
      wasAlreadyOpened: alreadyOpened,
    );
  }

  // ---------------------------------------------------------------------------
  // Recurring Task Templates (Never Rewrite Historical Instances)
  // ---------------------------------------------------------------------------

  Future<TaskTemplate> createRecurringTemplate({
    required String title,
    String description = '',
    String priority = 'medium',
    String category = 'general',
    RecurrenceRule recurrence = const RecurrenceRule(),
    List<SubtaskDraft> defaultSubtasks = const [],
    String? linkedHabitId,
    String? linkedGoalId,
    LocalDate? effectiveFromDate,
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final effDate =
        (effectiveFromDate ?? LocalDate.fromDateTime(ts.toLocal()));
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.taskTemplates).insert(
            TaskTemplatesCompanion.insert(
              id: id,
              title: trimmed,
              description: Value(description.trim()),
              priority: Value(priority),
              category: Value(category.trim()),
              recurrenceJson: Value(recurrence.toJsonString()),
              defaultSubtasksJson: Value(
                jsonEncode(defaultSubtasks.map((s) => s.toJson()).toList()),
              ),
              linkedHabitId: Value(linkedHabitId),
              linkedGoalId: Value(linkedGoalId),
              effectiveFromDate: effDate.toIsoString(),
              isActive: const Value(true),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'task_templates',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'title': trimmed,
          'effective_from_date': effDate.toIsoString(),
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'tasks',
        action: ActivityAction.create,
        entityType: 'task_template',
        entityId: id,
        summary: 'Created recurring task template "$trimmed"',
        now: ts,
      );
    });

    // If `effDate` is already opened, immediately materialize today's instance.
    if (await isDayOpened(effDate)) {
      await openDay(effDate, now: ts);
    }

    return (_db.select(_db.taskTemplates)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Updates a recurring template ONLY for future generations; historical
  /// `task_instances` are NEVER mutated (Section 5B).
  Future<void> updateRecurringTemplate({
    required String templateId,
    String? title,
    String? description,
    String? priority,
    String? category,
    RecurrenceRule? recurrence,
    bool? isActive,
    DateTime? now,
  }) async {
    final existing = await (_db.select(_db.taskTemplates)
          ..where((t) => t.id.equals(templateId)))
        .getSingle();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.taskTemplates)
            ..where((t) => t.id.equals(templateId)))
          .write(
        TaskTemplatesCompanion(
          title: title != null ? Value(title.trim()) : const Value.absent(),
          description: description != null
              ? Value(description.trim())
              : const Value.absent(),
          priority: priority != null ? Value(priority) : const Value.absent(),
          category:
              category != null ? Value(category.trim()) : const Value.absent(),
          recurrenceJson: recurrence != null
              ? Value(recurrence.toJsonString())
              : const Value.absent(),
          isActive: isActive != null ? Value(isActive) : const Value.absent(),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'task_templates',
        entityId: templateId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {
          'title': ?title?.trim(),
          'is_active': ?isActive,
        },
        now: ts,
      );
    });
  }

  Stream<List<TaskTemplate>> watchActiveTemplates() {
    return (_db.select(_db.taskTemplates)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
  }

  // ---------------------------------------------------------------------------
  // Manual One-Time Tasks, Subtasks & Completion
  // ---------------------------------------------------------------------------

  Future<TaskInstance> createManualTask({
    required String title,
    String description = '',
    String priority = 'medium',
    String category = 'general',
    required LocalDate dueDate,
    int? estimatedMinutes,
    List<SubtaskDraft> subtasks = const [],
    String? linkedHabitId,
    String? linkedGoalId,
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final dueStr = dueDate.toIsoString();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.taskInstances).insert(
            TaskInstancesCompanion.insert(
              id: id,
              isRecurring: const Value(false),
              title: trimmed,
              description: Value(description.trim()),
              priority: Value(priority),
              category: Value(category.trim()),
              originalDueDate: dueStr,
              currentDisplayDate: dueStr,
              estimatedMinutes: Value(estimatedMinutes),
              linkedHabitId: Value(linkedHabitId),
              linkedGoalId: Value(linkedGoalId),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );

      for (var i = 0; i < subtasks.length; i++) {
        final s = subtasks[i];
        if (s.title.trim().isEmpty) continue;
        await _db.into(_db.taskSubtasks).insert(
              TaskSubtasksCompanion.insert(
                id: IdGenerator.nextId(),
                taskInstanceId: id,
                title: s.title.trim(),
                isRequired: Value(s.isRequired),
                sortOrder: Value(i),
                createdAt: iso,
                updatedAt: iso,
                lastModifiedBy: Value(deviceId),
              ),
            );
      }

      await _search.upsertDocument(
        entityType: 'task_instance',
        entityId: id,
        module: 'tasks',
        category: category.trim(),
        itemDate: dueStr,
        title: trimmed,
        body: description.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'task_instances',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'title': trimmed,
          'is_recurring': false,
          'original_due_date': dueStr,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'tasks',
        action: ActivityAction.create,
        entityType: 'task_instance',
        entityId: id,
        summary: 'Added task "$trimmed"',
        now: ts,
      );

      if (linkedGoalId != null) {
        await _goals.recalculateGoalProgress(linkedGoalId, now: ts);
      }
    });

    return (_db.select(_db.taskInstances)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Adds an optional or required subtask to an existing task instance.
  Future<TaskSubtask> addSubtask({
    required String taskInstanceId,
    required String title,
    bool isRequired = true,
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Subtask title cannot be empty.');
    }
    final existing = await (_db.select(_db.taskSubtasks)
          ..where(
            (t) =>
                t.taskInstanceId.equals(taskInstanceId) & t.deletedAt.isNull(),
          ))
        .get();
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.into(_db.taskSubtasks).insert(
          TaskSubtasksCompanion.insert(
            id: id,
            taskInstanceId: taskInstanceId,
            title: trimmed,
            isRequired: Value(isRequired),
            sortOrder: Value(existing.length),
            createdAt: iso,
            updatedAt: iso,
            lastModifiedBy: Value(deviceId),
          ),
        );
    return (_db.select(_db.taskSubtasks)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> toggleSubtask({
    required String subtaskId,
    required bool isCompleted,
    DateTime? now,
  }) async {
    final ts = (now ?? DateTime.now()).toUtc().toIso8601String();
    await (_db.update(_db.taskSubtasks)..where((t) => t.id.equals(subtaskId)))
        .write(
      TaskSubtasksCompanion(
        isCompleted: Value(isCompleted),
        updatedAt: Value(ts),
      ),
    );
  }

  /// Completes or reopens a task instance.
  ///
  /// - Enforces required subtask gating (`RequiredSubtasksIncompleteException`).
  /// - Records `completedLocalDate` in the actual completion period.
  /// - Automatically updates linked Habit (duplicate-free) and linked Goal.
  Future<void> setTaskCompleted({
    required String taskInstanceId,
    required bool isCompleted,
    LocalDate? completionDate,
    DateTime? now,
  }) async {
    final task = await (_db.select(_db.taskInstances)
          ..where((t) => t.id.equals(taskInstanceId)))
        .getSingle();

    if (isCompleted) {
      final subtasks = await (_db.select(_db.taskSubtasks)
            ..where(
              (t) =>
                  t.taskInstanceId.equals(taskInstanceId) &
                  t.deletedAt.isNull(),
            ))
          .get();
      final missingRequired =
          subtasks.where((s) => s.isRequired && !s.isCompleted).length;
      if (missingRequired > 0) {
        throw RequiredSubtasksIncompleteException(missingRequired);
      }
    }

    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final effectiveLocalDate =
        completionDate ?? LocalDate.fromDateTime(ts.toLocal());
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = task.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.taskInstances)
            ..where((t) => t.id.equals(taskInstanceId)))
          .write(
        TaskInstancesCompanion(
          isCompleted: Value(isCompleted),
          completedAt: Value(isCompleted ? iso : null),
          completedLocalDate:
              Value(isCompleted ? effectiveLocalDate.toIsoString() : null),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'task_instances',
        entityId: taskInstanceId,
        op: SyncOp.upsert,
        baseVersion: task.syncVersion,
        newVersion: nextVersion,
        changedFields: {
          'is_completed': isCompleted,
          'completed_local_date':
              isCompleted ? effectiveLocalDate.toIsoString() : null,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'tasks',
        action: isCompleted
            ? ActivityAction.completeTask
            : ActivityAction.reopenTask,
        entityType: 'task_instance',
        entityId: taskInstanceId,
        summary: '${isCompleted ? 'Completed' : 'Reopened'} task "${task.title}"',
        now: ts,
      );

      // Update linked Habit without duplicates
      if (task.linkedHabitId != null) {
        final habitDate = task.isRecurring
            ? LocalDate.parse(task.originalDueDate)
            : effectiveLocalDate;
        await _habits.syncFromLinkedTask(
          habitId: task.linkedHabitId!,
          localDate: habitDate,
          taskInstanceId: taskInstanceId,
          isCompleted: isCompleted,
          now: ts,
        );
      }

      // Recalculate linked Goal progress automatically
      if (task.linkedGoalId != null) {
        await _goals.recalculateGoalProgress(task.linkedGoalId!, now: ts);
      }
    });
  }

  Future<void> moveTaskToTrash(String taskInstanceId) async {
    final existing = await (_db.select(_db.taskInstances)
          ..where((t) => t.id.equals(taskInstanceId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.taskInstances)
            ..where((t) => t.id.equals(taskInstanceId)))
          .write(
        TaskInstancesCompanion(
          deletedAt: Value(nowIso),
          updatedAt: Value(nowIso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.removeDocument(
        entityType: 'task_instance',
        entityId: taskInstanceId,
      );
      await _syncJournal.recordMutation(
        tableName: 'task_instances',
        entityId: taskInstanceId,
        op: SyncOp.softDelete,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'deleted_at': nowIso},
      );
      await _activityLog.record(
        module: 'tasks',
        action: ActivityAction.delete,
        entityType: 'task_instance',
        entityId: taskInstanceId,
        summary: 'Moved task "${existing.title}" to Trash',
      );
      if (existing.linkedGoalId != null) {
        await _goals.recalculateGoalProgress(existing.linkedGoalId!);
      }
    });
  }

  /// Watches all active tasks displayed on [date] (both recurring instances for
  /// [date] and manual tasks currently displayed on [date]).
  Stream<List<TaskWithDetails>> watchTasksForDate(LocalDate date) {
    final dateStr = date.toIsoString();
    return _watchJoinedTasks(
      where: (t) =>
          t.deletedAt.isNull() &
          t.archivedAt.isNull() &
          t.currentDisplayDate.equals(dateStr),
    );
  }

  /// Watches upcoming tasks strictly after [afterDate].
  Stream<List<TaskWithDetails>> watchUpcomingTasks(LocalDate afterDate) {
    final dateStr = afterDate.toIsoString();
    return _watchJoinedTasks(
      where: (t) =>
          t.deletedAt.isNull() &
          t.archivedAt.isNull() &
          t.currentDisplayDate.isBiggerThanValue(dateStr),
    );
  }

  /// Watches all non-deleted, non-archived tasks (full history + active).
  Stream<List<TaskWithDetails>> watchAllTasks() {
    return _watchJoinedTasks(
      where: (t) => t.deletedAt.isNull() & t.archivedAt.isNull(),
    );
  }

  Stream<List<TaskWithDetails>> _watchJoinedTasks({
    required Expression<bool> Function($TaskInstancesTable t) where,
  }) {
    return watchTables(
      _db,
      [_db.taskInstances, _db.taskSubtasks, _db.taskPostponements],
      () async {
      final tasks = await (_db.select(_db.taskInstances)
            ..where(where)
            ..orderBy([
              (t) => OrderingTerm.asc(t.isCompleted),
              (t) => OrderingTerm.desc(t.currentDisplayDate),
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
          .get();
      if (tasks.isEmpty) return const <TaskWithDetails>[];

      final ids = tasks.map((t) => t.id).toList();
      final subtasks = await (_db.select(_db.taskSubtasks)
            ..where(
              (s) => s.taskInstanceId.isIn(ids) & s.deletedAt.isNull(),
            )
            ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
          .get();
      final postponements = await (_db.select(_db.taskPostponements)
            ..where(
              (p) => p.taskInstanceId.isIn(ids) & p.deletedAt.isNull(),
            )
            ..orderBy([(p) => OrderingTerm.desc(p.recordedAt)]))
          .get();

      return tasks.map((task) {
        return TaskWithDetails(
          task: task,
          subtasks:
              subtasks.where((s) => s.taskInstanceId == task.id).toList(),
          postponements:
              postponements.where((p) => p.taskInstanceId == task.id).toList(),
        );
      }).toList();
    });
  }

  /// Streams live daily/weekly/monthly/yearly recurring & manual task analytics.
  Stream<TaskAnalyticsBundle> watchAnalytics(LocalDate today) {
    return (_db.select(_db.taskInstances)..where((t) => t.deletedAt.isNull()))
        .watch()
        .map(
          (rows) => TaskAnalyticsCalculator.compute(
            allNonDeletedTasks: rows,
            today: today,
          ),
        );
  }

  // ---------------------------------------------------------------------------
  // Focus Sessions (Offline Deep Work Timer Persistence)
  // ---------------------------------------------------------------------------

  Future<FocusSession> startFocusSession({
    int plannedMinutes = 25,
    String? taskInstanceId,
    String? goalId,
    String notes = '',
    DateTime? now,
  }) async {
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.into(_db.focusSessions).insert(
          FocusSessionsCompanion.insert(
            id: id,
            taskInstanceId: Value(taskInstanceId),
            goalId: Value(goalId),
            startedAt: iso,
            plannedMinutes: Value(plannedMinutes),
            status: const Value('running'),
            notes: Value(notes.trim()),
            createdAt: iso,
            updatedAt: iso,
            lastModifiedBy: Value(deviceId),
          ),
        );
    return (_db.select(_db.focusSessions)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> completeFocusSession({
    required String sessionId,
    required int actualMinutes,
    String status = 'completed',
    DateTime? now,
  }) async {
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    await (_db.update(_db.focusSessions)..where((t) => t.id.equals(sessionId)))
        .write(
      FocusSessionsCompanion(
        endedAt: Value(iso),
        actualMinutes: Value(actualMinutes),
        status: Value(status),
        updatedAt: Value(iso),
      ),
    );
  }

  Stream<List<FocusSession>> watchRecentFocusSessions({int limit = 10}) {
    return (_db.select(_db.focusSessions)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
          ..limit(limit))
        .watch();
  }

  static List<SubtaskDraft> _parseSubtaskDrafts(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map(
            (m) => SubtaskDraft.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
