import '../../../core/utils/local_date.dart';
import 'habit_recurrence.dart';

/// Period completion summary (weekly / monthly / yearly) for a Habit.
class HabitPeriodStats {
  const HabitPeriodStats({
    required this.completedDays,
    required this.scheduledDays,
    required this.restDays,
  });

  final int completedDays;
  final int scheduledDays;
  final int restDays;

  double get completionRate =>
      scheduledDays == 0 ? 0.0 : (completedDays / scheduledDays).clamp(0.0, 1.0);
}

/// Complete computed analytics snapshot for a single Habit.
class HabitAnalytics {
  const HabitAnalytics({
    required this.completedToday,
    required this.isRestDayToday,
    required this.currentStreak,
    required this.longestStreak,
    required this.weekly,
    required this.monthly,
    required this.yearly,
  });

  final bool completedToday;
  final bool isRestDayToday;
  final int currentStreak;
  final int longestStreak;
  final HabitPeriodStats weekly;
  final HabitPeriodStats monthly;
  final HabitPeriodStats yearly;
}

/// Pure Dart habit streak and period-statistics calculator.
///
/// Enforces Section 5D:
/// - Rest days (configured via [RestDaysConfig] or logged as `'rest'`) do NOT
///   break streaks and are excluded from scheduled denominators.
/// - Non-scheduled recurrence days do NOT break streaks.
abstract final class HabitStatsCalculator {
  static HabitAnalytics compute({
    required RecurrenceRule recurrence,
    required RestDaysConfig restDays,
    required LocalDate createdDate,
    required LocalDate today,
    required Map<String, String> statusByDate, // localDate -> completed|rest|skipped
  }) {
    final todayIso = today.toIsoString();
    final todayStatus = statusByDate[todayIso];
    final isRestToday = todayStatus == 'rest' || restDays.isRestDay(today);
    final completedToday = todayStatus == 'completed';

    // Current & longest streak walking chronologically from createdDate -> today
    var longestStreak = 0;
    var runningStreak = 0;

    final start =
        createdDate.compareTo(today) <= 0 ? createdDate : today;
    var cursor = start;
    while (cursor.compareTo(today) <= 0) {
      final iso = cursor.toIsoString();
      final status = statusByDate[iso];
      final isRest = status == 'rest' || restDays.isRestDay(cursor);
      final isScheduled =
          !isRest && recurrence.occursOn(cursor, effectiveFromDate: createdDate);

      if (status == 'completed') {
        runningStreak += 1;
        if (runningStreak > longestStreak) longestStreak = runningStreak;
      } else if (isRest || !isScheduled) {
        // Rest days and unscheduled recurrence days preserve active streaks.
      } else if (cursor == today) {
        // Today is still in progress: don't zero out yesterday's active streak
        // before the day ends.
      } else {
        runningStreak = 0;
      }

      cursor = cursor.addDays(1);
    }

    // Weekly window: Monday -> today (ISO week containing today)
    final todayDt = today.toLocalDateTime();
    final weekStart = today.addDays(-(todayDt.weekday - 1));
    final monthStart = LocalDate(today.year, today.month, 1);
    final yearStart = LocalDate(today.year, 1, 1);

    return HabitAnalytics(
      completedToday: completedToday,
      isRestDayToday: isRestToday,
      currentStreak: runningStreak,
      longestStreak: longestStreak,
      weekly: _computePeriod(
        from: weekStart,
        to: today,
        createdDate: createdDate,
        recurrence: recurrence,
        restDays: restDays,
        statusByDate: statusByDate,
      ),
      monthly: _computePeriod(
        from: monthStart,
        to: today,
        createdDate: createdDate,
        recurrence: recurrence,
        restDays: restDays,
        statusByDate: statusByDate,
      ),
      yearly: _computePeriod(
        from: yearStart,
        to: today,
        createdDate: createdDate,
        recurrence: recurrence,
        restDays: restDays,
        statusByDate: statusByDate,
      ),
    );
  }

  static HabitPeriodStats _computePeriod({
    required LocalDate from,
    required LocalDate to,
    required LocalDate createdDate,
    required RecurrenceRule recurrence,
    required RestDaysConfig restDays,
    required Map<String, String> statusByDate,
  }) {
    final effectiveStart =
        from.compareTo(createdDate) < 0 ? createdDate : from;
    if (effectiveStart.compareTo(to) > 0) {
      return const HabitPeriodStats(
        completedDays: 0,
        scheduledDays: 0,
        restDays: 0,
      );
    }

    var completed = 0;
    var scheduled = 0;
    var rests = 0;
    var cursor = effectiveStart;

    while (cursor.compareTo(to) <= 0) {
      final iso = cursor.toIsoString();
      final status = statusByDate[iso];
      final isRest = status == 'rest' || restDays.isRestDay(cursor);
      final isScheduled =
          !isRest && recurrence.occursOn(cursor, effectiveFromDate: createdDate);

      if (isRest) {
        rests += 1;
      } else if (isScheduled) {
        scheduled += 1;
      }
      if (status == 'completed') {
        completed += 1;
      }
      cursor = cursor.addDays(1);
    }

    return HabitPeriodStats(
      completedDays: completed,
      scheduledDays: scheduled,
      restDays: rests,
    );
  }
}
