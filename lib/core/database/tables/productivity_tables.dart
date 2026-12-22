import 'package:drift/drift.dart';

import 'entity_mixins.dart';

// -----------------------------------------------------------------------------
// Task Management & Focus Sessions
// -----------------------------------------------------------------------------

/// Records the exact calendar days (`YYYY-MM-DD`) on which the user opened
/// Today, guaranteeing Today stays empty until opened and daily recurring
/// instances are generated idempotently.
class DayActivations extends Table {
  TextColumn get localDate => text()();
  TextColumn get openedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {localDate};
}

/// Reusable recurring task definitions. Editing a template updates future
/// generated instances without mutating historical [TaskInstances].
class TaskTemplates extends Table with SyncableEntityColumns {
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get category => text().withDefault(const Constant('general'))();
  TextColumn get recurrenceJson => text().withDefault(const Constant('{}'))();
  TextColumn get defaultSubtasksJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get linkedHabitId =>
      text().nullable().references(Habits, #id, onDelete: KeyAction.setNull)();
  TextColumn get linkedGoalId =>
      text().nullable().references(Goals, #id, onDelete: KeyAction.setNull)();
  TextColumn get effectiveFromDate => text()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

/// Concrete daily recurring instances and manually created one-time tasks.
class TaskInstances extends Table with SyncableEntityColumns {
  TextColumn get templateId => text()
      .nullable()
      .references(TaskTemplates, #id, onDelete: KeyAction.setNull)();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get category => text().withDefault(const Constant('general'))();

  /// Original calendar due date (`YYYY-MM-DD`), never overwritten on carryover.
  TextColumn get originalDueDate => text()();

  /// Current active calendar date (`YYYY-MM-DD`) after automatic carryover.
  TextColumn get currentDisplayDate => text()();
  IntColumn get estimatedMinutes => integer().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get completedAt => text().nullable()();
  TextColumn get completedLocalDate => text().nullable()();
  TextColumn get linkedHabitId =>
      text().nullable().references(Habits, #id, onDelete: KeyAction.setNull)();
  TextColumn get linkedGoalId =>
      text().nullable().references(Goals, #id, onDelete: KeyAction.setNull)();
}

/// Optional subtasks for a task instance. Required subtasks gate parent
/// completion without double-counting in task statistics.
class TaskSubtasks extends Table with SyncableEntityColumns {
  TextColumn get taskInstanceId =>
      text().references(TaskInstances, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  BoolColumn get isRequired => boolean().withDefault(const Constant(true))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Full postponement / automatic carryover audit trail for manual one-time tasks.
class TaskPostponements extends Table with SyncableEntityColumns {
  TextColumn get taskInstanceId =>
      text().references(TaskInstances, #id, onDelete: KeyAction.cascade)();
  TextColumn get fromDate => text()();
  TextColumn get toDate => text()();
  TextColumn get reason => text().withDefault(const Constant('auto_carryover'))();
  TextColumn get recordedAt => text()();
}

/// Offline focus / deep-work timer sessions linked optionally to tasks/goals.
class FocusSessions extends Table with SyncableEntityColumns {
  TextColumn get taskInstanceId => text()
      .nullable()
      .references(TaskInstances, #id, onDelete: KeyAction.setNull)();
  TextColumn get goalId =>
      text().nullable().references(Goals, #id, onDelete: KeyAction.setNull)();
  TextColumn get startedAt => text()();
  TextColumn get endedAt => text().nullable()();
  IntColumn get plannedMinutes => integer().withDefault(const Constant(25))();
  IntColumn get actualMinutes => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('running'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

// -----------------------------------------------------------------------------
// Goals
// -----------------------------------------------------------------------------

/// Dedicated Goal records supporting 4 progress calculation methods:
/// `tasks`, `milestones`, `numeric`, and `manual`.
class Goals extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get startDate => text()();
  TextColumn get targetDate => text().nullable()();
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get category => text().withDefault(const Constant('personal'))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get progressMethod => text().withDefault(const Constant('tasks'))();
  RealColumn get startValue => real().withDefault(const Constant(0.0))();
  RealColumn get targetValue => real().withDefault(const Constant(100.0))();
  RealColumn get currentValue => real().withDefault(const Constant(0.0))();
  TextColumn get unit => text().withDefault(const Constant(''))();
  RealColumn get manualProgressPct => real().withDefault(const Constant(0.0))();
  RealColumn get cachedProgressPct => real().withDefault(const Constant(0.0))();
}

/// Milestones belonging to a [Goals] record.
class GoalMilestones extends Table with SyncableEntityColumns {
  TextColumn get goalId =>
      text().references(Goals, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();
  TextColumn get targetDate => text().nullable()();
  RealColumn get weight => real().withDefault(const Constant(1.0))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get completedAt => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Numeric measurable progress check-ins for a [Goals] record.
class GoalMeasurements extends Table with SyncableEntityColumns {
  TextColumn get goalId =>
      text().references(Goals, #id, onDelete: KeyAction.cascade)();
  TextColumn get recordedDate => text()();
  RealColumn get value => real()();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

// -----------------------------------------------------------------------------
// Habits
// -----------------------------------------------------------------------------

/// Habit library supporting flexible recurrence and non-streak-breaking rest days.
class Habits extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get category => text().withDefault(const Constant('personal'))();
  TextColumn get recurrenceJson =>
      text().withDefault(const Constant('{"type":"daily"}'))();
  TextColumn get restDaysJson => text().withDefault(const Constant('[]'))();
  IntColumn get targetPerPeriod => integer().withDefault(const Constant(1))();
  TextColumn get colorToken => text().withDefault(const Constant('accent'))();
  TextColumn get iconName => text().withDefault(const Constant('activity'))();
  TextColumn get linkedGoalId =>
      text().nullable().references(Goals, #id, onDelete: KeyAction.setNull)();
}

/// Daily habit history. Uniqueness on `(habitId, localDate)` prevents duplicate
/// completion records when updated via linked recurring tasks.
class HabitLogs extends Table with SyncableEntityColumns {
  TextColumn get habitId =>
      text().references(Habits, #id, onDelete: KeyAction.cascade)();
  TextColumn get localDate => text()();
  TextColumn get status => text().withDefault(const Constant('completed'))();
  TextColumn get sourceTaskInstanceId => text()
      .nullable()
      .references(TaskInstances, #id, onDelete: KeyAction.setNull)();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {habitId, localDate},
      ];
}

// -----------------------------------------------------------------------------
// Quick Notes & Central Notes
// -----------------------------------------------------------------------------

/// Central Notes store capturing global Quick Notes with destination routing
/// (`general`, `script`, `title`, `prompt`, `custom_section`).
class Notes extends Table with SyncableEntityColumns {
  TextColumn get title => text()();
  TextColumn get bodyMarkdown => text().withDefault(const Constant(''))();
  TextColumn get category => text().withDefault(const Constant('general'))();
  TextColumn get destinationType =>
      text().withDefault(const Constant('general'))();
  TextColumn get destinationTargetId => text().nullable()();
  TextColumn get customSectionId => text().nullable()();
  TextColumn get noteDate => text()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
}
