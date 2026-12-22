import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../productivity/productivity_providers.dart';
import '../data/habit_repository.dart';
import '../domain/habit_recurrence.dart';

/// Live offline Habit Tracking screen featuring daily tracking, non-breaking
/// rest days, streaks, and Weekly / Monthly / Yearly completion analytics.
class HabitsScreen extends ConsumerStatefulWidget {
  const HabitsScreen({super.key});

  @override
  ConsumerState<HabitsScreen> createState() => _HabitsScreenState();
}

class _HabitsScreenState extends ConsumerState<HabitsScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final today = ref.watch(currentLocalDateProvider);
    final repo = ref.watch(habitRepositoryProvider);
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: StreamBuilder<List<HabitWithStats>>(
            stream: repo.watchHabitsWithStats(
              today: today,
              archivedOnly: _showArchived,
            ),
            builder: (context, snapshot) {
              final habits = snapshot.data ?? const <HabitWithStats>[];
              return ListView(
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
                          'Habits',
                          style: LifeOsTypography.largeTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                      ),
                      LifeOsSecondaryButton(
                        label: 'New Habit',
                        icon: LucideIcons.plus,
                        onPressed: () => _openCreateHabitDialog(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.md),
                  LifeOsSegmentedControl<bool>(
                    selected: _showArchived,
                    onChanged: (v) => setState(() => _showArchived = v),
                    segments: const [
                      LifeOsSegment(value: false, label: 'Active'),
                      LifeOsSegment(value: true, label: 'Archived'),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),
                  if (habits.isEmpty)
                    LifeOsCard(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.activity,
                            size: 32,
                            color: theme.textTertiary,
                          ),
                          const SizedBox(height: LifeOsSpacing.md),
                          Text(
                            _showArchived
                                ? 'No archived habits'
                                : 'No habits tracked yet',
                            style: LifeOsTypography.cardTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Link recurring tasks to any habit to update streaks automatically without duplicate logs.',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    for (final item in habits)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: LifeOsSpacing.cardPadding),
                        child: LifeOsCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  LifeOsCheckbox(
                                    value: item.analytics.completedToday,
                                    semanticLabel: item.habit.name,
                                    onChanged: (_) => repo.toggleHabitCompletion(
                                      habitId: item.habit.id,
                                      localDate: today,
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.habit.name,
                                          style: LifeOsTypography.cardTitle
                                              .copyWith(
                                            color: theme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          item.analytics.isRestDayToday
                                              ? 'Rest day today · Streak protected'
                                              : '${item.habit.category} · Best streak: ${item.analytics.longestStreak}d',
                                          style: LifeOsTypography.caption
                                              .copyWith(
                                            color: theme.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.accentSoft,
                                      borderRadius: LifeOsRadii.pillRadius,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.flame,
                                          size: 14,
                                          color: theme.accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${item.analytics.currentStreak}d',
                                          style:
                                              LifeOsTypography.caption.copyWith(
                                            color: theme.accent,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures:
                                                LifeOsTypography.tabularFigures,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: LifeOsSpacing.md),
                              // Weekly / Monthly / Yearly progress bars
                              Row(
                                children: [
                                  _HabitPeriodBar(
                                    label: 'Week',
                                    ratio: item.analytics.weekly.completionRate,
                                    color: theme.accent,
                                  ),
                                  const SizedBox(width: 10),
                                  _HabitPeriodBar(
                                    label: 'Month',
                                    ratio: item.analytics.monthly.completionRate,
                                    color: theme.emerald,
                                  ),
                                  const SizedBox(width: 10),
                                  _HabitPeriodBar(
                                    label: 'Year',
                                    ratio: item.analytics.yearly.completionRate,
                                    color: theme.cyan,
                                  ),
                                ],
                              ),
                              const SizedBox(height: LifeOsSpacing.md),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (!item.analytics.isRestDayToday)
                                    LifeOsSecondaryButton(
                                      label: 'Rest Day',
                                      onPressed: () => repo.markRestDay(
                                        habitId: item.habit.id,
                                        localDate: today,
                                      ),
                                    ),
                                  LifeOsSecondaryButton(
                                    label: _showArchived ? 'Restore' : 'Archive',
                                    icon: LucideIcons.archive,
                                    onPressed: () => repo.archiveHabit(
                                      item.habit.id,
                                      archive: !_showArchived,
                                    ),
                                  ),
                                  LifeOsSecondaryButton(
                                    label: 'Trash',
                                    icon: LucideIcons.trash2,
                                    onPressed: () =>
                                        repo.moveToTrash(item.habit.id),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateHabitDialog(BuildContext context) async {
    final res = await showDialog<(String, String, RecurrenceType, List<int>)>(
      context: context,
      builder: (_) => const _CreateHabitDialog(),
    );
    if (res == null) return;
    await ref.read(habitRepositoryProvider).createHabit(
          name: res.$1,
          category: res.$2,
          recurrence: RecurrenceRule(type: res.$3),
          restDays: RestDaysConfig(weekdays: res.$4),
        );
  }
}

class _HabitPeriodBar extends StatelessWidget {
  const _HabitPeriodBar({
    required this.label,
    required this.ratio,
    required this.color,
  });

  final String label;
  final double ratio;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: LifeOsTypography.caption
                    .copyWith(color: theme.textSecondary),
              ),
              const Spacer(),
              Text(
                '${(ratio * 100).round()}%',
                style: LifeOsTypography.caption.copyWith(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontFeatures: LifeOsTypography.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LifeOsProgressBar(progress: ratio, activeColor: color, height: 6),
        ],
      ),
    );
  }
}

class _CreateHabitDialog extends StatefulWidget {
  const _CreateHabitDialog();

  @override
  State<_CreateHabitDialog> createState() => _CreateHabitDialogState();
}

class _CreateHabitDialogState extends State<_CreateHabitDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _catCtrl = TextEditingController(text: 'personal');
  RecurrenceType _recurrence = RecurrenceType.daily;
  final Set<int> _restWeekdays = {};

  static const List<(int, String)> _days = [
    (1, 'M'),
    (2, 'T'),
    (3, 'W'),
    (4, 'T'),
    (5, 'F'),
    (6, 'S'),
    (7, 'S'),
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _catCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Habit'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Habit name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _catCtrl,
              decoration: const InputDecoration(hintText: 'Category'),
            ),
            const SizedBox(height: 12),
            LifeOsSegmentedControl<RecurrenceType>(
              selected: _recurrence,
              onChanged: (v) => setState(() => _recurrence = v),
              segments: const [
                LifeOsSegment(value: RecurrenceType.daily, label: 'Daily'),
                LifeOsSegment(value: RecurrenceType.weekdays, label: 'Weekdays'),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Rest days (streak-protected):'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final (dayNum, label) in _days)
                  LifeOsFilterChip(
                    label: label,
                    selected: _restWeekdays.contains(dayNum),
                    onTap: () {
                      setState(() {
                        if (!_restWeekdays.remove(dayNum)) {
                          _restWeekdays.add(dayNum);
                        }
                      });
                    },
                  ),
              ],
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
            if (_nameCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop((
              _nameCtrl.text.trim(),
              _catCtrl.text.trim().isEmpty ? 'personal' : _catCtrl.text.trim(),
              _recurrence,
              _restWeekdays.toList()..sort(),
            ));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
