import '../../../core/database/app_database.dart';
import '../../../core/utils/local_date.dart';

/// Period completion metrics for Deep Voice Practice drills (strictly separate
/// from measurable vocal improvement metrics like pitch/resonance).
class VoicePeriodStats {
  const VoicePeriodStats({
    required this.completedCount,
    required this.totalCount,
  });

  final int completedCount;
  final int totalCount;

  double get completionRate =>
      totalCount == 0 ? 0.0 : (completedCount / totalCount).clamp(0.0, 1.0);
  int get percent => (completionRate * 100).round();
}

class VoicePracticeAnalytics {
  const VoicePracticeAnalytics({
    required this.today,
    required this.weekly,
    required this.monthly,
    required this.yearly,
    required this.perExerciseCompletionRate,
  });

  final VoicePeriodStats today;
  final VoicePeriodStats weekly;
  final VoicePeriodStats monthly;
  final VoicePeriodStats yearly;

  /// Exercise ID -> historical completion rate (0.0..1.0) across recorded items.
  final Map<String, double> perExerciseCompletionRate;
}

/// Computes Deep Voice Practice daily, weekly, monthly, yearly, and per-exercise
/// progress without retroactive distortion when new exercises are added later
/// (`effective_from_date` creates items only from that day onward — Section 5I).
abstract final class VoiceStatsCalculator {
  static VoicePracticeAnalytics compute({
    required List<VoiceSessionItem> allItems,
    required LocalDate today,
  }) {
    final active = allItems.where((i) => i.deletedAt == null).toList();
    final todayIso = today.toIsoString();

    final todayDt = today.toLocalDateTime();
    final weekStart = today.addDays(-(todayDt.weekday - 1));
    final weekEnd = weekStart.addDays(6);
    final monthStart = LocalDate(today.year, today.month, 1);
    final monthEnd = LocalDate(
      today.year,
      today.month,
      DateTime(today.year, today.month + 1, 0).day,
    );
    final yearStart = LocalDate(today.year, 1, 1);
    final yearEnd = LocalDate(today.year, 12, 31);

    VoicePeriodStats forRange(LocalDate start, LocalDate end) {
      final sIso = start.toIsoString();
      final eIso = end.toIsoString();
      final bucket = active.where(
        (i) => i.localDate.compareTo(sIso) >= 0 && i.localDate.compareTo(eIso) <= 0,
      );
      final total = bucket.length;
      final done = bucket.where((i) => i.isCompleted).length;
      return VoicePeriodStats(completedCount: done, totalCount: total);
    }

    final todayItems = active.where((i) => i.localDate == todayIso).toList();
    final todayStats = VoicePeriodStats(
      completedCount: todayItems.where((i) => i.isCompleted).length,
      totalCount: todayItems.length,
    );

    final byExercise = <String, List<VoiceSessionItem>>{};
    for (final item in active) {
      byExercise.putIfAbsent(item.exerciseId, () => []).add(item);
    }
    final perExercise = <String, double>{};
    for (final entry in byExercise.entries) {
      final done = entry.value.where((i) => i.isCompleted).length;
      perExercise[entry.key] =
          entry.value.isEmpty ? 0.0 : done / entry.value.length;
    }

    return VoicePracticeAnalytics(
      today: todayStats,
      weekly: forRange(weekStart, weekEnd),
      monthly: forRange(monthStart, monthEnd),
      yearly: forRange(yearStart, yearEnd),
      perExerciseCompletionRate: perExercise,
    );
  }
}
