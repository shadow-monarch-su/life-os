/// Supported Goal progress calculation strategies (Section 5C).
enum GoalProgressMethod {
  tasks('tasks'),
  milestones('milestones'),
  numeric('numeric'),
  manual('manual');

  const GoalProgressMethod(this.dbValue);
  final String dbValue;

  static GoalProgressMethod fromString(String raw) {
    return GoalProgressMethod.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => GoalProgressMethod.tasks,
    );
  }
}

/// Pure Dart calculator for all 4 Goal progress methods.
abstract final class GoalProgressCalculator {
  /// Returns normalized percentage in `[0.0, 100.0]`.
  static double calculatePercent({
    required GoalProgressMethod method,
    int completedTasks = 0,
    int totalTasks = 0,
    double completedMilestoneWeight = 0,
    double totalMilestoneWeight = 0,
    double startValue = 0,
    double currentValue = 0,
    double targetValue = 100,
    double manualProgressPct = 0,
  }) {
    final ratio = switch (method) {
      GoalProgressMethod.tasks =>
        totalTasks <= 0 ? 0.0 : completedTasks / totalTasks,
      GoalProgressMethod.milestones => totalMilestoneWeight <= 0
          ? 0.0
          : completedMilestoneWeight / totalMilestoneWeight,
      GoalProgressMethod.numeric => _numericRatio(
          start: startValue,
          current: currentValue,
          target: targetValue,
        ),
      GoalProgressMethod.manual => manualProgressPct / 100.0,
    };

    return (ratio.clamp(0.0, 1.0)) * 100.0;
  }

  /// Handles both ascending targets (e.g. 0 -> 100 videos) and descending
  /// targets (e.g. 125 Hz -> 95 Hz fundamental pitch) safely.
  static double _numericRatio({
    required double start,
    required double current,
    required double target,
  }) {
    final span = target - start;
    if (span == 0) return current >= target ? 1.0 : 0.0;
    return (current - start) / span;
  }
}
