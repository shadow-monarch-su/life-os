import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/utils/local_date.dart';
import '../../habits/domain/habit_recurrence.dart';
import '../../productivity/productivity_providers.dart';
import '../data/task_repository.dart';
import '../domain/task_analytics_calculator.dart';

enum _TasksTab { today, upcoming, all, templates }

/// Complete Today & Task Management screen implementing Section 5B and matching
/// the approved Liquid Glass Tasks layout.
class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  _TasksTab _tab = _TasksTab.today;
  LocalDate? _selectedDay;
  final Set<String> _expandedTaskIds = {};
  bool _showPeriodStats = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final today = ref.watch(currentLocalDateProvider);
    final activeDate = _selectedDay ?? today;
    final taskRepo = ref.watch(taskRepositoryProvider);
    final isTodayOpened = ref.watch(todayOpenedProvider).asData?.value ?? false;
    final analytics = ref.watch(taskAnalyticsProvider).asData?.value;
    final templates =
        ref.watch(taskTemplatesProvider).asData?.value ?? const <TaskTemplate>[];

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    final todayDt = today.toLocalDateTime();
    final monday = today.addDays(-(todayDt.weekday - 1));
    final weekDays = List<LocalDate>.generate(7, (i) => monday.addDays(i));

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
              // Header
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tasks',
                      style: LifeOsTypography.largeTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                  LifeOsSecondaryButton(
                    label: _tab == _TasksTab.templates
                        ? 'New Template'
                        : 'Add Task',
                    icon: LucideIcons.plus,
                    onPressed: () {
                      if (_tab == _TasksTab.templates) {
                        _openCreateTemplateDialog(context, today);
                      } else {
                        _openCreateManualTaskDialog(context, activeDate);
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // Segmented Liquid Glass Control (Today | Upcoming | All | Templates)
              LifeOsSegmentedControl<_TasksTab>(
                selected: _tab,
                onChanged: (v) => setState(() => _tab = v),
                segments: const [
                  LifeOsSegment(value: _TasksTab.today, label: 'Today'),
                  LifeOsSegment(value: _TasksTab.upcoming, label: 'Upcoming'),
                  LifeOsSegment(value: _TasksTab.all, label: 'All'),
                  LifeOsSegment(value: _TasksTab.templates, label: 'Repeat'),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              if (_tab == _TasksTab.today) ...[
                // 7-Day Week Strip matching approved mockup
                Row(
                  children: [
                    for (final day in weekDays)
                      Expanded(
                        child: LifeOsPressable(
                          onTap: () => setState(() => _selectedDay = day),
                          semanticLabel: day.toIsoString(),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: day == activeDate
                                  ? theme.accentSoft
                                  : Colors.transparent,
                              borderRadius: LifeOsRadii.smallControlRadius,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  DateFormat('E').format(day.toLocalDateTime()),
                                  style: LifeOsTypography.caption.copyWith(
                                    color: day == activeDate
                                        ? theme.accent
                                        : theme.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${day.day}',
                                  style: LifeOsTypography.bodyMedium.copyWith(
                                    fontWeight: day == activeDate
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: day == activeDate
                                        ? theme.accent
                                        : theme.textPrimary,
                                    fontFeatures:
                                        LifeOsTypography.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: LifeOsSpacing.cardPadding),

                // Recurring-Only Progress Card + Expandable Weekly/Monthly/Yearly Analytics
                _ProgressOverviewCard(
                  analytics: analytics,
                  showPeriodStats: _showPeriodStats,
                  onTogglePeriodStats: () =>
                      setState(() => _showPeriodStats = !_showPeriodStats),
                ),
                const SizedBox(height: LifeOsSpacing.cardPadding),

                // Empty-until-opened Today Gate
                if (activeDate == today && !isTodayOpened)
                  LifeOsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Start Today',
                          style: LifeOsTypography.sectionTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Today stays clear until you open it. Opening Today generates scheduled recurring tasks (${templates.where((t) => t.isActive).length} active templates) and carries forward unfinished manual tasks.',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        ),
                        const SizedBox(height: LifeOsSpacing.cardPadding),
                        LifeOsPrimaryButton(
                          label: 'Open Today',
                          icon: LucideIcons.play,
                          expanded: true,
                          onPressed: () => taskRepo.openDay(today),
                        ),
                      ],
                    ),
                  )
                else
                  StreamBuilder<List<TaskWithDetails>>(
                    stream: taskRepo.watchTasksForDate(activeDate),
                    builder: (context, snapshot) {
                      final items =
                          snapshot.data ?? const <TaskWithDetails>[];
                      return _PriorityGroupedTaskList(
                        items: items,
                        emptyMessage: activeDate == today
                            ? 'No tasks for today. Add a manual task or create recurring templates in Repeat.'
                            : 'No tasks recorded on ${activeDate.toIsoString()}.',
                        expandedTaskIds: _expandedTaskIds,
                        onToggleExpand: (id) {
                          setState(() {
                            if (_expandedTaskIds.contains(id)) {
                              _expandedTaskIds.remove(id);
                            } else {
                              _expandedTaskIds.add(id);
                            }
                          });
                        },
                        onToggleComplete: (item) =>
                            _toggleTask(context, item, today),
                        onToggleSubtask: (subId, done) => taskRepo.toggleSubtask(
                          subtaskId: subId,
                          isCompleted: done,
                        ),
                        onAddSubtask: (taskId) =>
                            _openAddSubtaskDialog(context, taskId),
                        onMoveToTrash: (taskId) =>
                            taskRepo.moveTaskToTrash(taskId),
                      );
                    },
                  ),
              ] else if (_tab == _TasksTab.upcoming) ...[
                StreamBuilder<List<TaskWithDetails>>(
                  stream: taskRepo.watchUpcomingTasks(today),
                  builder: (context, snapshot) {
                    return _PriorityGroupedTaskList(
                      items: snapshot.data ?? const <TaskWithDetails>[],
                      emptyMessage: 'No upcoming tasks scheduled after today.',
                      expandedTaskIds: _expandedTaskIds,
                      onToggleExpand: (id) {
                        setState(() {
                          if (!_expandedTaskIds.remove(id)) {
                            _expandedTaskIds.add(id);
                          }
                        });
                      },
                      onToggleComplete: (item) =>
                          _toggleTask(context, item, today),
                      onToggleSubtask: (subId, done) => taskRepo.toggleSubtask(
                        subtaskId: subId,
                        isCompleted: done,
                      ),
                      onAddSubtask: (taskId) =>
                          _openAddSubtaskDialog(context, taskId),
                      onMoveToTrash: (taskId) =>
                          taskRepo.moveTaskToTrash(taskId),
                    );
                  },
                ),
              ] else if (_tab == _TasksTab.all) ...[
                StreamBuilder<List<TaskWithDetails>>(
                  stream: taskRepo.watchAllTasks(),
                  builder: (context, snapshot) {
                    return _PriorityGroupedTaskList(
                      items: snapshot.data ?? const <TaskWithDetails>[],
                      emptyMessage: 'No task history recorded yet.',
                      expandedTaskIds: _expandedTaskIds,
                      onToggleExpand: (id) {
                        setState(() {
                          if (!_expandedTaskIds.remove(id)) {
                            _expandedTaskIds.add(id);
                          }
                        });
                      },
                      onToggleComplete: (item) =>
                          _toggleTask(context, item, today),
                      onToggleSubtask: (subId, done) => taskRepo.toggleSubtask(
                        subtaskId: subId,
                        isCompleted: done,
                      ),
                      onAddSubtask: (taskId) =>
                          _openAddSubtaskDialog(context, taskId),
                      onMoveToTrash: (taskId) =>
                          taskRepo.moveTaskToTrash(taskId),
                    );
                  },
                ),
              ] else ...[
                // Recurring Templates Tab
                Text(
                  'Editing a recurring template applies only to future generated days — past task history is never rewritten.',
                  style: LifeOsTypography.secondary
                      .copyWith(color: theme.textSecondary),
                ),
                const SizedBox(height: LifeOsSpacing.md),
                if (templates.isEmpty)
                  LifeOsCard(
                    child: Column(
                      children: [
                        Text(
                          'No recurring task templates yet',
                          style: LifeOsTypography.cardTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        LifeOsPrimaryButton(
                          label: 'Create Recurring Template',
                          icon: LucideIcons.plus,
                          onPressed: () =>
                              _openCreateTemplateDialog(context, today),
                        ),
                      ],
                    ),
                  )
                else
                  for (final tpl in templates)
                    Padding(
                      padding: const EdgeInsets.only(bottom: LifeOsSpacing.md),
                      child: LifeOsCard(
                        isSecondary: true,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tpl.title,
                                    style: LifeOsTypography.cardTitle
                                        .copyWith(color: theme.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${RecurrenceRule.fromJsonString(tpl.recurrenceJson).type.value} · Effective ${tpl.effectiveFromDate}',
                                    style: LifeOsTypography.caption
                                        .copyWith(color: theme.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            LifeOsPriorityBadge(
                              priority: _parsePriority(tpl.priority),
                            ),
                            const SizedBox(width: 8),
                            LifeOsSwitch(
                              value: tpl.isActive,
                              semanticLabel: 'Active ${tpl.title}',
                              onChanged: (active) =>
                                  taskRepo.updateRecurringTemplate(
                                templateId: tpl.id,
                                isActive: active,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleTask(
    BuildContext context,
    TaskWithDetails item,
    LocalDate today,
  ) async {
    try {
      await ref.read(taskRepositoryProvider).setTaskCompleted(
            taskInstanceId: item.task.id,
            isCompleted: !item.task.isCompleted,
            completionDate: today,
          );
    } on RequiredSubtasksIncompleteException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openCreateManualTaskDialog(
    BuildContext context,
    LocalDate dueDate,
  ) async {
    final goals = await ref.read(goalRepositoryProvider).listActiveGoals();
    final habits = await ref.read(habitRepositoryProvider).listActiveHabits();
    if (!context.mounted) return;

    final result = await showDialog<_TaskFormResult>(
      context: context,
      builder: (_) => _TaskFormDialog(
        isRecurring: false,
        goals: goals,
        habits: habits,
      ),
    );
    if (result == null) return;
    await ref.read(taskRepositoryProvider).createManualTask(
          title: result.title,
          description: result.description,
          priority: result.priority,
          category: result.category,
          dueDate: dueDate,
          linkedGoalId: result.linkedGoalId,
          linkedHabitId: result.linkedHabitId,
        );
  }

  Future<void> _openCreateTemplateDialog(
    BuildContext context,
    LocalDate today,
  ) async {
    final goals = await ref.read(goalRepositoryProvider).listActiveGoals();
    final habits = await ref.read(habitRepositoryProvider).listActiveHabits();
    if (!context.mounted) return;

    final result = await showDialog<_TaskFormResult>(
      context: context,
      builder: (_) => _TaskFormDialog(
        isRecurring: true,
        goals: goals,
        habits: habits,
      ),
    );
    if (result == null) return;
    await ref.read(taskRepositoryProvider).createRecurringTemplate(
          title: result.title,
          description: result.description,
          priority: result.priority,
          category: result.category,
          recurrence: result.recurrence,
          linkedGoalId: result.linkedGoalId,
          linkedHabitId: result.linkedHabitId,
          effectiveFromDate: today,
        );
  }

  Future<void> _openAddSubtaskDialog(
    BuildContext context,
    String taskInstanceId,
  ) async {
    final result = await showDialog<(String, bool)>(
      context: context,
      builder: (_) => const _AddSubtaskDialog(),
    );
    if (result == null || result.$1.trim().isEmpty) return;
    await ref.read(taskRepositoryProvider).addSubtask(
          taskInstanceId: taskInstanceId,
          title: result.$1.trim(),
          isRequired: result.$2,
        );
  }

  static LifeOsPriority _parsePriority(String raw) {
    return switch (raw) {
      'high' => LifeOsPriority.high,
      'low' => LifeOsPriority.low,
      _ => LifeOsPriority.medium,
    };
  }
}

class _ProgressOverviewCard extends StatelessWidget {
  const _ProgressOverviewCard({
    required this.analytics,
    required this.showPeriodStats,
    required this.onTogglePeriodStats,
  });

  final TaskAnalyticsBundle? analytics;
  final bool showPeriodStats;
  final VoidCallback onTogglePeriodStats;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final rec = analytics?.todayRecurring ??
        const RecurringTaskStats(completedCount: 0, totalCount: 0, missedCount: 0);
    final man = analytics?.todayManual ??
        const ManualTaskStats(
          dueInPeriod: 0,
          completedInPeriod: 0,
          missedInOriginalPeriod: 0,
          activeCarriedOver: 0,
        );

    return LifeOsCard(
      onTap: onTogglePeriodStats,
      semanticLabel: 'Today recurring progress and analytics',
      child: Column(
        children: [
          Row(
            children: [
              LifeOsProgressRing(progress: rec.completionRate, size: 58),
              const SizedBox(width: LifeOsSpacing.cardPadding),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Today's Recurring Progress",
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${rec.completedCount} of ${rec.totalCount} recurring · ${man.completedInPeriod} manual done today',
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                showPeriodStats
                    ? LucideIcons.chevronUp
                    : LucideIcons.chevronRight,
                size: 18,
                color: theme.textSecondary,
              ),
            ],
          ),
          if (showPeriodStats && analytics != null) ...[
            const SizedBox(height: LifeOsSpacing.cardPadding),
            const Divider(),
            const SizedBox(height: LifeOsSpacing.md),
            Row(
              children: [
                _PeriodStatColumn(
                  label: 'This Week',
                  recurring: analytics!.weeklyRecurring,
                  manualDone: analytics!.weeklyManual.completedInPeriod,
                ),
                _PeriodStatColumn(
                  label: 'This Month',
                  recurring: analytics!.monthlyRecurring,
                  manualDone: analytics!.monthlyManual.completedInPeriod,
                ),
                _PeriodStatColumn(
                  label: 'This Year',
                  recurring: analytics!.yearlyRecurring,
                  manualDone: analytics!.yearlyManual.completedInPeriod,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PeriodStatColumn extends StatelessWidget {
  const _PeriodStatColumn({
    required this.label,
    required this.recurring,
    required this.manualDone,
  });

  final String label;
  final RecurringTaskStats recurring;
  final int manualDone;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: LifeOsTypography.caption.copyWith(color: theme.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            '${(recurring.completionRate * 100).round()}%',
            style: LifeOsTypography.metric(fontSize: 20, color: theme.textPrimary),
          ),
          Text(
            '${recurring.completedCount}/${recurring.totalCount} rec · $manualDone man',
            style: LifeOsTypography.caption
                .copyWith(fontSize: 11, color: theme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _PriorityGroupedTaskList extends StatelessWidget {
  const _PriorityGroupedTaskList({
    required this.items,
    required this.emptyMessage,
    required this.expandedTaskIds,
    required this.onToggleExpand,
    required this.onToggleComplete,
    required this.onToggleSubtask,
    required this.onAddSubtask,
    required this.onMoveToTrash,
  });

  final List<TaskWithDetails> items;
  final String emptyMessage;
  final Set<String> expandedTaskIds;
  final ValueChanged<String> onToggleExpand;
  final ValueChanged<TaskWithDetails> onToggleComplete;
  final void Function(String subtaskId, bool completed) onToggleSubtask;
  final ValueChanged<String> onAddSubtask;
  final ValueChanged<String> onMoveToTrash;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    if (items.isEmpty) {
      return LifeOsCard(
        child: Text(
          emptyMessage,
          style: LifeOsTypography.secondary.copyWith(color: theme.textSecondary),
        ),
      );
    }

    final groups = [
      ('High Priority', LifeOsPriority.high, items.where((i) => i.task.priority == 'high').toList()),
      ('Medium Priority', LifeOsPriority.medium, items.where((i) => i.task.priority == 'medium').toList()),
      ('Low Priority', LifeOsPriority.low, items.where((i) => i.task.priority == 'low').toList()),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (header, priority, groupItems) in groups)
          if (groupItems.isNotEmpty) ...[
            LifeOsPrioritySectionHeader(
              title: header,
              count: groupItems.length,
              priority: priority,
            ),
            LifeOsCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < groupItems.length; i++) ...[
                    if (i > 0) const Divider(),
                    _TaskItemTile(
                      item: groupItems[i],
                      expanded: expandedTaskIds.contains(groupItems[i].task.id),
                      onToggleExpand: () => onToggleExpand(groupItems[i].task.id),
                      onToggleComplete: () => onToggleComplete(groupItems[i]),
                      onToggleSubtask: onToggleSubtask,
                      onAddSubtask: () => onAddSubtask(groupItems[i].task.id),
                      onMoveToTrash: () => onMoveToTrash(groupItems[i].task.id),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: LifeOsSpacing.md),
          ],
      ],
    );
  }
}

class _TaskItemTile extends StatelessWidget {
  const _TaskItemTile({
    required this.item,
    required this.expanded,
    required this.onToggleExpand,
    required this.onToggleComplete,
    required this.onToggleSubtask,
    required this.onAddSubtask,
    required this.onMoveToTrash,
  });

  final TaskWithDetails item;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onToggleComplete;
  final void Function(String subtaskId, bool completed) onToggleSubtask;
  final VoidCallback onAddSubtask;
  final VoidCallback onMoveToTrash;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final task = item.task;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            LifeOsCheckbox(
              value: task.isCompleted,
              semanticLabel: task.title,
              onChanged: (_) => onToggleComplete(),
            ),
            Expanded(
              child: LifeOsPressable(
                onTap: onToggleExpand,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: LifeOsTypography.bodyMedium.copyWith(
                          color: task.isCompleted
                              ? theme.textSecondary
                              : theme.textPrimary,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (task.isRecurring) 'Recurring' else 'Manual',
                          task.category,
                          if (item.isCarriedOver)
                            'Carried from ${task.originalDueDate} (${item.postponements.length}x)',
                          if (item.subtasks.isNotEmpty)
                            '${item.subtasks.where((s) => s.isCompleted).length}/${item.subtasks.length} subtasks',
                        ].join(' · '),
                        style: LifeOsTypography.caption.copyWith(
                          color: item.isCarriedOver
                              ? theme.amber
                              : theme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Subtasks & actions',
              onPressed: onToggleExpand,
              icon: Icon(
                expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                size: 18,
                color: theme.textSecondary,
              ),
            ),
          ],
        ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(44, 0, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (task.description.isNotEmpty) ...[
                  Text(
                    task.description,
                    style: LifeOsTypography.secondary
                        .copyWith(color: theme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                ],
                for (final sub in item.subtasks)
                  Row(
                    children: [
                      LifeOsCheckbox(
                        value: sub.isCompleted,
                        circular: false,
                        semanticLabel: sub.title,
                        onChanged: (v) => onToggleSubtask(sub.id, v),
                      ),
                      Expanded(
                        child: Text(
                          sub.isRequired
                              ? '${sub.title} (Required)'
                              : sub.title,
                          style: LifeOsTypography.secondary.copyWith(
                            color: sub.isCompleted
                                ? theme.textSecondary
                                : theme.textPrimary,
                            decoration: sub.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    LifeOsSecondaryButton(
                      label: 'Add Subtask',
                      icon: LucideIcons.plus,
                      onPressed: onAddSubtask,
                    ),
                    LifeOsSecondaryButton(
                      label: 'Move to Trash',
                      icon: LucideIcons.trash2,
                      onPressed: onMoveToTrash,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TaskFormResult {
  const _TaskFormResult({
    required this.title,
    required this.description,
    required this.priority,
    required this.category,
    required this.recurrence,
    this.linkedGoalId,
    this.linkedHabitId,
  });

  final String title;
  final String description;
  final String priority;
  final String category;
  final RecurrenceRule recurrence;
  final String? linkedGoalId;
  final String? linkedHabitId;
}

class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({
    required this.isRecurring,
    required this.goals,
    required this.habits,
  });

  final bool isRecurring;
  final List<Goal> goals;
  final List<Habit> habits;

  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _catCtrl = TextEditingController(text: 'general');
  String _priority = 'medium';
  RecurrenceType _recurrenceType = RecurrenceType.daily;
  String? _linkedGoalId;
  String? _linkedHabitId;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _catCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.isRecurring ? 'New Recurring Template' : 'New Manual Task',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Task title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(hintText: 'Description (optional)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _catCtrl,
              decoration: const InputDecoration(hintText: 'Category'),
            ),
            const SizedBox(height: 12),
            LifeOsSegmentedControl<String>(
              selected: _priority,
              onChanged: (v) => setState(() => _priority = v),
              segments: const [
                LifeOsSegment(value: 'high', label: 'High'),
                LifeOsSegment(value: 'medium', label: 'Medium'),
                LifeOsSegment(value: 'low', label: 'Low'),
              ],
            ),
            if (widget.isRecurring) ...[
              const SizedBox(height: 12),
              LifeOsSegmentedControl<RecurrenceType>(
                selected: _recurrenceType,
                onChanged: (v) => setState(() => _recurrenceType = v),
                segments: const [
                  LifeOsSegment(value: RecurrenceType.daily, label: 'Daily'),
                  LifeOsSegment(
                    value: RecurrenceType.weekdays,
                    label: 'Weekdays',
                  ),
                ],
              ),
            ],
            if (widget.habits.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _linkedHabitId,
                decoration: const InputDecoration(labelText: 'Link Habit (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('None')),
                  for (final h in widget.habits)
                    DropdownMenuItem<String?>(value: h.id, child: Text(h.name)),
                ],
                onChanged: (v) => setState(() => _linkedHabitId = v),
              ),
            ],
            if (widget.goals.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: _linkedGoalId,
                decoration: const InputDecoration(labelText: 'Link Goal (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('None')),
                  for (final g in widget.goals)
                    DropdownMenuItem<String?>(value: g.id, child: Text(g.name)),
                ],
                onChanged: (v) => setState(() => _linkedGoalId = v),
              ),
            ],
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
            if (_titleCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(
              _TaskFormResult(
                title: _titleCtrl.text.trim(),
                description: _descCtrl.text.trim(),
                priority: _priority,
                category: _catCtrl.text.trim().isEmpty
                    ? 'general'
                    : _catCtrl.text.trim(),
                recurrence: RecurrenceRule(type: _recurrenceType),
                linkedGoalId: _linkedGoalId,
                linkedHabitId: _linkedHabitId,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AddSubtaskDialog extends StatefulWidget {
  const _AddSubtaskDialog();

  @override
  State<_AddSubtaskDialog> createState() => _AddSubtaskDialogState();
}

class _AddSubtaskDialogState extends State<_AddSubtaskDialog> {
  final TextEditingController _ctrl = TextEditingController();
  bool _required = true;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Subtask'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Subtask title'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: Text('Required to complete parent')),
              LifeOsSwitch(
                value: _required,
                onChanged: (v) => setState(() => _required = v),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop((_ctrl.text, _required)),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
