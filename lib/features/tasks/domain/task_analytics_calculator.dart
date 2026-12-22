import '../../../core/database/app_database.dart';
import '../../../core/utils/local_date.dart';

/// Recurring-only completion summary (daily / weekly / monthly / yearly).
///
/// Enforces Section 5B: manual one-time tasks are strictly excluded from the
/// recurring progress bar, and subtasks are never double-counted.
class RecurringTaskStats {
  const RecurringTaskStats({
    required this.completedCount,
    required this.totalCount,
    required this.missedCount,
  });

  final int completedCount;
  final int totalCount;
  final int missedCount;

  double get completionRate =>
      totalCount == 0 ? 0.0 : (completedCount / totalCount).clamp(0.0, 1.0);
}

/// Separate analytics for manually created one-time tasks.
///
/// Enforces Section 5B:
/// - Missed manual tasks remain recorded as missed in their original due-date
///   period.
/// - Completion is recorded in the actual completion period (`completedLocalDate`).
/// - Carried-over tasks are never double-counted.
class ManualTaskStats {
  const ManualTaskStats({
    required this.dueInPeriod,
    required this.completedInPeriod,
    required this.missedInOriginalPeriod,
    required this.activeCarriedOver,
  });

  final int dueInPeriod;
  final int completedInPeriod;
  final int missedInOriginalPeriod;
  final int activeCarriedOver;
}

/// Aggregated task analytics across Today, Week, Month, and Year.
class TaskAnalyticsBundle {
  const TaskAnalyticsBundle({
    required this.todayRecurring,
    required this.weeklyRecurring,
    required this.monthlyRecurring,
    required this.yearlyRecurring,
    required this.todayManual,
    required this.weeklyManual,
    required this.monthlyManual,
    required this.yearlyManual,
  });

  final RecurringTaskStats todayRecurring;
  final RecurringTaskStats weeklyRecurring;
  final RecurringTaskStats monthlyRecurring;
  final RecurringTaskStats yearlyRecurring;
  final ManualTaskStats todayManual;
  final ManualTaskStats weeklyManual;
  final ManualTaskStats monthlyManual;
  final ManualTaskStats yearlyManual;
}

/// Pure Dart task progress & analytics calculator.
abstract final class TaskAnalyticsCalculator {
  static TaskAnalyticsBundle compute({
    required List<TaskInstance> allNonDeletedTasks,
    required LocalDate today,
  }) {
    final todayDt = today.toLocalDateTime();
    final weekStart = today.addDays(-(todayDt.weekday - 1));
    final monthStart = LocalDate(today.year, today.month, 1);
    final yearStart = LocalDate(today.year, 1, 1);

    final recurring =
        allNonDeletedTasks.where((t) => t.isRecurring && t.deletedAt == null).toList();
    final manual =
        allNonDeletedTasks.where((t) => !t.isRecurring && t.deletedAt == null).toList();

    return TaskAnalyticsBundle(
      todayRecurring: _recurringInRange(recurring, from: today, to: today, today: today),
      weeklyRecurring: _recurringInRange(recurring, from: weekStart, to: today, today: today),
      monthlyRecurring: _recurringInRange(recurring, from: monthStart, to: today, today: today),
      yearlyRecurring: _recurringInRange(recurring, from: yearStart, to: today, today: today),
      todayManual: _manualInRange(manual, from: today, to: today, today: today),
      weeklyManual: _manualInRange(manual, from: weekStart, to: today, today: today),
      monthlyManual: _manualInRange(manual, from: monthStart, to: today, today: today),
      yearlyManual: _manualInRange(manual, from: yearStart, to: today, today: today),
    );
  }

  static RecurringTaskStats _recurringInRange(
    List<TaskInstance> recurring, {
    required LocalDate from,
    required LocalDate to,
    required LocalDate today,
  }) {
    final fromIso = from.toIsoString();
    final toIso = to.toIsoString();
    final todayIso = today.toIsoString();

    var total = 0;
    var completed = 0;
    var missed = 0;

    for (final task in recurring) {
      if (task.originalDueDate.compareTo(fromIso) < 0 ||
          task.originalDueDate.compareTo(toIso) > 0) {
        continue;
      }
      total += 1;
      if (task.isCompleted) {
        completed += 1;
      } else if (task.originalDueDate.compareTo(todayIso) < 0) {
        missed += 1;
      }
    }

    return RecurringTaskStats(
      completedCount: completed,
      totalCount: total,
      missedCount: missed,
    );
  }

  static ManualTaskStats _manualInRange(
    List<TaskInstance> manual, {
    required LocalDate from,
    required LocalDate to,
    required LocalDate today,
  }) {
    final fromIso = from.toIsoString();
    final toIso = to.toIsoString();
    final todayIso = today.toIsoString();

    var dueInPeriod = 0;
    var completedInPeriod = 0;
    var missedInOriginalPeriod = 0;
    var activeCarriedOver = 0;

    for (final task in manual) {
      final dueInWindow = task.originalDueDate.compareTo(fromIso) >= 0 &&
          task.originalDueDate.compareTo(toIso) <= 0;

      if (dueInWindow) {
        dueInPeriod += 1;
        final wasPastDue = task.originalDueDate.compareTo(todayIso) < 0;
        final completedLate = task.isCompleted &&
            task.completedLocalDate != null &&
            task.completedLocalDate!.compareTo(task.originalDueDate) > 0;
        if ((!task.isCompleted && wasPastDue) || completedLate) {
          missedInOriginalPeriod += 1;
        }
      }

      if (task.isCompleted &&
          task.completedLocalDate != null &&
          task.completedLocalDate!.compareTo(fromIso) >= 0 &&
          task.completedLocalDate!.compareTo(toIso) <= 0) {
        completedInPeriod += 1;
      }

      if (!task.isCompleted &&
          task.originalDueDate.compareTo(todayIso) < 0 &&
          task.currentDisplayDate.compareTo(todayIso) >= 0) {
        activeCarriedOver += 1;
      }
    }

    return ManualTaskStats(
      dueInPeriod: dueInPeriod,
      completedInPeriod: completedInPeriod,
      missedInOriginalPeriod: missedInOriginalPeriod,
      activeCarriedOver: activeCarriedOver,
    );
  }
}
