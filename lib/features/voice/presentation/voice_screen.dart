import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/local_date.dart';
import '../../advanced/advanced_providers.dart';
import '../../productivity/productivity_providers.dart';
import '../data/voice_repository.dart';
import '../domain/voice_stats_calculator.dart';

enum _VoiceTab { today, metrics, archive }

/// Offline-first Deep Voice Practice module (Section 5I):
/// - Daily fresh drill checklist with task, daily, weekly, monthly, yearly bars
/// - Adding a new recurring exercise updates today forward without distorting past history
/// - Historical archive preserving both completed & incomplete past sessions
/// - Dedicated Vocal Improvement Metrics separated from practice completion counts
class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  _VoiceTab _tab = _VoiceTab.today;
  bool _initializedToday = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final today = ref.watch(currentLocalDateProvider);
    final repo = ref.watch(voiceRepositoryProvider);
    final analytics = ref.watch(voiceAnalyticsProvider).asData?.value;

    if (!_initializedToday) {
      _initializedToday = true;
      Future.microtask(() => repo.ensureSessionForDate(today));
    }

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              LifeOsSpacing.screenMargin,
              16,
              LifeOsSpacing.screenMargin,
              bottomReserve,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Deep Voice Practice',
                      style: LifeOsTypography.largeTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                  LifeOsSecondaryButton(
                    label: _tab == _VoiceTab.metrics
                        ? 'Log Metric'
                        : 'New Exercise',
                    icon: LucideIcons.plus,
                    onPressed: () {
                      if (_tab == _VoiceTab.metrics) {
                        _openLogMetricDialog(context, today);
                      } else {
                        _openAddExerciseDialog(context, today);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              LifeOsSegmentedControl<_VoiceTab>(
                selected: _tab,
                onChanged: (v) => setState(() => _tab = v),
                segments: const [
                  LifeOsSegment(value: _VoiceTab.today, label: 'Today Drills'),
                  LifeOsSegment(value: _VoiceTab.metrics, label: 'Vocal Metrics'),
                  LifeOsSegment(value: _VoiceTab.archive, label: 'Archive'),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // Daily / Weekly / Monthly / Yearly Practice Progress Card
              if (analytics != null)
                LifeOsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Practice Completion',
                                  style: LifeOsTypography.sectionTitle
                                      .copyWith(color: theme.textPrimary),
                                ),
                                Text(
                                  '${analytics.today.completedCount} of ${analytics.today.totalCount} drills completed today',
                                  style: LifeOsTypography.secondary
                                      .copyWith(color: theme.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          LifeOsProgressRing(
                            progress: analytics.today.completionRate,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniPeriodStat(
                              label: 'Week',
                              stats: analytics.weekly,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MiniPeriodStat(
                              label: 'Month',
                              stats: analytics.monthly,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MiniPeriodStat(
                              label: 'Year',
                              stats: analytics.yearly,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: LifeOsSpacing.md),

              if (_tab == _VoiceTab.today)
                StreamBuilder<List<VoiceDailyDrill>>(
                  stream: repo.watchDailyDrills(today),
                  builder: (context, snapshot) {
                    final drills = snapshot.data ?? const <VoiceDailyDrill>[];
                    if (drills.isEmpty) {
                      return LifeOsCard(
                        child: Column(
                          children: [
                            Icon(
                              LucideIcons.mic,
                              size: 32,
                              color: theme.textTertiary,
                            ),
                            const SizedBox(height: LifeOsSpacing.md),
                            Text(
                              'No recurring voice drills yet',
                              style: LifeOsTypography.cardTitle
                                  .copyWith(color: theme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Add daily drills (humming resonance, diaphragmatic breathing, articulation). New exercises update progress from today onward without distorting past history.',
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final drill in drills)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: LifeOsSpacing.sm),
                            child: LifeOsCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      LifeOsCheckbox(
                                        value: drill.sessionItem.isCompleted,
                                        semanticLabel: drill.exercise.title,
                                        onChanged: (done) =>
                                            repo.toggleDrillCompleted(
                                          sessionItemId: drill.sessionItem.id,
                                          isCompleted: done,
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              drill.exercise.title,
                                              style: LifeOsTypography.bodyMedium
                                                  .copyWith(
                                                color: theme.textPrimary,
                                                decoration: drill.sessionItem
                                                        .isCompleted
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                              ),
                                            ),
                                            Text(
                                              '${drill.exercise.durationMinutes} min · Since ${drill.exercise.effectiveFromDate}',
                                              style: LifeOsTypography.caption
                                                  .copyWith(
                                                color: theme.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${((analytics?.perExerciseCompletionRate[drill.exercise.id] ?? 0) * 100).round()}%',
                                        style: LifeOsTypography.caption.copyWith(
                                          color: theme.accent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  LifeOsProgressBar(
                                    progress: analytics
                                            ?.perExerciseCompletionRate[
                                        drill.exercise.id] ??
                                        0.0,
                                    activeColor: theme.emerald,
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                )
              else if (_tab == _VoiceTab.metrics)
                StreamBuilder<List<VoiceMeasurement>>(
                  stream: repo.watchMeasurements(),
                  builder: (context, snapshot) {
                    final metrics =
                        snapshot.data ?? const <VoiceMeasurement>[];
                    if (metrics.isEmpty) {
                      return LifeOsCard(
                        child: Text(
                          'Track measurable vocal improvements separately from daily drill streaks (e.g., Baseline Pitch in Hz, Chest Resonance 1–10, Articulation Clarity).',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final m in metrics)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: LifeOsSpacing.sm),
                            child: LifeOsCard(
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m.metricName,
                                          style: LifeOsTypography.cardTitle
                                              .copyWith(
                                            color: theme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          '${m.recordedDate}${m.notes.isNotEmpty ? ' · ${m.notes}' : ''}',
                                          style: LifeOsTypography.caption
                                              .copyWith(
                                            color: theme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${m.metricValue} ${m.unit}'.trim(),
                                    style: LifeOsTypography.metric(
                                      fontSize: 20,
                                      color: theme.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                )
              else
                StreamBuilder<List<VoiceDailyDrill>>(
                  stream: repo.watchArchiveHistory(today),
                  builder: (context, snapshot) {
                    final past = snapshot.data ?? const <VoiceDailyDrill>[];
                    if (past.isEmpty) {
                      return LifeOsCard(
                        child: Text(
                          'Past days’ completed and missed voice drills are archived automatically here every morning.',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final item in past)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: LifeOsCard(
                              isSecondary: true,
                              child: Row(
                                children: [
                                  Icon(
                                    item.sessionItem.isCompleted
                                        ? LucideIcons.circleCheck
                                        : LucideIcons.circleX,
                                    size: 18,
                                    color: item.sessionItem.isCompleted
                                        ? theme.emerald
                                        : theme.amber,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      item.exercise.title,
                                      style: LifeOsTypography.bodyMedium
                                          .copyWith(color: theme.textPrimary),
                                    ),
                                  ),
                                  Text(
                                    item.sessionItem.localDate,
                                    style: LifeOsTypography.caption
                                        .copyWith(color: theme.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAddExerciseDialog(
    BuildContext context,
    LocalDate today,
  ) async {
    final res = await showDialog<(String, int)>(
      context: context,
      builder: (_) => const _AddVoiceExerciseDialog(),
    );
    if (res == null) return;
    await ref.read(voiceRepositoryProvider).createExercise(
          title: res.$1,
          durationMinutes: res.$2,
          effectiveFromDate: today,
        );
  }

  Future<void> _openLogMetricDialog(
    BuildContext context,
    LocalDate today,
  ) async {
    final res = await showDialog<(String, double, String, String)>(
      context: context,
      builder: (_) => const _LogVoiceMetricDialog(),
    );
    if (res == null) return;
    await ref.read(voiceRepositoryProvider).recordVocalMeasurement(
          metricName: res.$1,
          metricValue: res.$2,
          unit: res.$3,
          notes: res.$4,
          recordedDate: today,
        );
  }
}

class _MiniPeriodStat extends StatelessWidget {
  const _MiniPeriodStat({required this.label, required this.stats});

  final String label;
  final VoicePeriodStats stats;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label · ${stats.percent}%',
          style: LifeOsTypography.caption.copyWith(
            color: theme.textSecondary,
            fontFeatures: LifeOsTypography.tabularFigures,
          ),
        ),
        const SizedBox(height: 4),
        LifeOsProgressBar(progress: stats.completionRate),
      ],
    );
  }
}

class _AddVoiceExerciseDialog extends StatefulWidget {
  const _AddVoiceExerciseDialog();

  @override
  State<_AddVoiceExerciseDialog> createState() =>
      _AddVoiceExerciseDialogState();
}

class _AddVoiceExerciseDialogState extends State<_AddVoiceExerciseDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _minCtrl = TextEditingController(text: '10');

  @override
  void dispose() {
    _titleCtrl.dispose();
    _minCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Daily Voice Exercise'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Exercise (e.g. Chest Resonance Humming)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _minCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Duration (minutes)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (_titleCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop((
              _titleCtrl.text.trim(),
              int.tryParse(_minCtrl.text.trim()) ?? 10,
            ));
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _LogVoiceMetricDialog extends StatefulWidget {
  const _LogVoiceMetricDialog();

  @override
  State<_LogVoiceMetricDialog> createState() => _LogVoiceMetricDialogState();
}

class _LogVoiceMetricDialogState extends State<_LogVoiceMetricDialog> {
  final TextEditingController _nameCtrl =
      TextEditingController(text: 'Baseline Pitch');
  final TextEditingController _valCtrl = TextEditingController();
  final TextEditingController _unitCtrl = TextEditingController(text: 'Hz');
  final TextEditingController _notesCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _valCtrl.dispose();
    _unitCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Log Vocal Improvement Metric'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Metric Name'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _valCtrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Measured value'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _unitCtrl,
              decoration: const InputDecoration(labelText: 'Unit (Hz, /10, dB)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(hintText: 'Notes (optional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final v = double.tryParse(_valCtrl.text.trim());
            if (_nameCtrl.text.trim().isEmpty || v == null) return;
            Navigator.of(context).pop((
              _nameCtrl.text.trim(),
              v,
              _unitCtrl.text.trim(),
              _notesCtrl.text.trim(),
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
