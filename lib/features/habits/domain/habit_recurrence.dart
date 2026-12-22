import 'dart:convert';

import '../../../core/utils/local_date.dart';

/// Recurrence cadence configuration for Habits and recurring Tasks/Voice drills.
enum RecurrenceType {
  daily('daily'),
  weekdays('weekdays'),
  specificDays('specific_days'),
  everyNDays('every_n_days');

  const RecurrenceType(this.value);
  final String value;

  static RecurrenceType fromString(String? raw) {
    return RecurrenceType.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => RecurrenceType.daily,
    );
  }
}

/// Strongly typed recurrence rule serialized to/from SQLite JSON columns.
class RecurrenceRule {
  const RecurrenceRule({
    this.type = RecurrenceType.daily,
    this.daysOfWeek = const [1, 2, 3, 4, 5, 6, 7], // ISO: 1=Mon .. 7=Sun
    this.intervalDays = 1,
  });

  factory RecurrenceRule.fromJsonString(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return const RecurrenceRule();
      final type = RecurrenceType.fromString(decoded['type'] as String?);
      final rawDays = decoded['days_of_week'];
      final days = rawDays is List
          ? rawDays.whereType<num>().map((e) => e.toInt()).toList()
          : const [1, 2, 3, 4, 5, 6, 7];
      final interval = (decoded['interval_days'] as num?)?.toInt() ?? 1;
      return RecurrenceRule(
        type: type,
        daysOfWeek: days.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : days,
        intervalDays: interval < 1 ? 1 : interval,
      );
    } catch (_) {
      return const RecurrenceRule();
    }
  }

  final RecurrenceType type;
  final List<int> daysOfWeek;
  final int intervalDays;

  String toJsonString() => jsonEncode({
        'type': type.value,
        'days_of_week': daysOfWeek,
        'interval_days': intervalDays,
      });

  /// Returns `true` if this rule schedules an occurrence on [date] given the
  /// entity's [effectiveFromDate]. Never schedules before [effectiveFromDate].
  bool occursOn(LocalDate date, {required LocalDate effectiveFromDate}) {
    if (date.compareTo(effectiveFromDate) < 0) return false;
    final weekday = date.toLocalDateTime().weekday; // 1=Mon .. 7=Sun
    return switch (type) {
      RecurrenceType.daily => true,
      RecurrenceType.weekdays => weekday >= 1 && weekday <= 5,
      RecurrenceType.specificDays => daysOfWeek.contains(weekday),
      RecurrenceType.everyNDays =>
        date.toLocalDateTime().difference(effectiveFromDate.toLocalDateTime()).inDays %
                intervalDays ==
            0,
    };
  }
}

/// Rest-day specification for Habits (supports recurring weekdays such as
/// Sunday=7 and/or explicit `YYYY-MM-DD` rest dates).
class RestDaysConfig {
  const RestDaysConfig({
    this.weekdays = const [],
    this.explicitDates = const [],
  });

  factory RestDaysConfig.fromJsonString(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is List) {
        // Shorthand list of ISO weekday ints `[6, 7]` or date strings
        final weekdays = decoded.whereType<num>().map((e) => e.toInt()).toList();
        final dates = decoded.whereType<String>().toList();
        return RestDaysConfig(weekdays: weekdays, explicitDates: dates);
      }
      if (decoded is Map) {
        final rawWeekdays = decoded['weekdays'];
        final rawDates = decoded['dates'];
        return RestDaysConfig(
          weekdays: rawWeekdays is List
              ? rawWeekdays.whereType<num>().map((e) => e.toInt()).toList()
              : const [],
          explicitDates: rawDates is List
              ? rawDates.whereType<String>().toList()
              : const [],
        );
      }
      return const RestDaysConfig();
    } catch (_) {
      return const RestDaysConfig();
    }
  }

  final List<int> weekdays;
  final List<String> explicitDates;

  String toJsonString() => jsonEncode({
        'weekdays': weekdays,
        'dates': explicitDates,
      });

  bool isRestDay(LocalDate date) {
    if (weekdays.contains(date.toLocalDateTime().weekday)) return true;
    return explicitDates.contains(date.toIsoString());
  }
}
