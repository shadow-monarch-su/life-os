import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/settings/settings_service.dart';
import '../../../core/utils/local_date.dart';
import '../../creator/creator_providers.dart';
import '../../creator/data/content_studio_repository.dart';
import '../../goals/data/goal_repository.dart';
import '../../habits/data/habit_repository.dart';
import '../../notes/presentation/quick_note_sheet.dart';
import '../../productivity/productivity_providers.dart';
import '../../tasks/data/task_repository.dart';
import '../../tasks/domain/task_analytics_calculator.dart';

/// Live Customizable Command Center Dashboard preserving the locked Phase 3
/// Light & Dark Liquid Glass visual design.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _focusTimer;
  String? _activeFocusSessionId;
  final int _plannedMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _focusRunning = false;

  @override
  void dispose() {
    _focusTimer?.cancel();
    super.dispose();
  }

  Future<void> _toggleFocusSession() async {
    if (_focusRunning) {
      _focusTimer?.cancel();
      setState(() => _focusRunning = false);
      return;
    }

    if (_activeFocusSessionId == null) {
      final session = await ref.read(taskRepositoryProvider).startFocusSession(
            plannedMinutes: _plannedMinutes,
          );
      _activeFocusSessionId = session.id;
    }

    setState(() => _focusRunning = true);
    _focusTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        final id = _activeFocusSessionId;
        _activeFocusSessionId = null;
        setState(() {
          _focusRunning = false;
          _remainingSeconds = _plannedMinutes * 60;
        });
        if (id != null) {
          await ref.read(taskRepositoryProvider).completeFocusSession(
                sessionId: id,
                actualMinutes: _plannedMinutes,
              );
        }
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  Future<void> _finishFocusEarly() async {
    _focusTimer?.cancel();
    final id = _activeFocusSessionId;
    final elapsedMin = ((_plannedMinutes * 60 - _remainingSeconds) / 60).ceil();
    _activeFocusSessionId = null;
    setState(() {
      _focusRunning = false;
      _remainingSeconds = _plannedMinutes * 60;
    });
    if (id != null) {
      await ref.read(taskRepositoryProvider).completeFocusSession(
            sessionId: id,
            actualMinutes: elapsedMin < 1 ? 1 : elapsedMin,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final settings =
        ref.watch(settingsStreamProvider).asData?.value ?? const LifeOsSettings();
    final unreadCount =
        ref.watch(unreadNotificationCountProvider).asData?.value ?? 0;
    final today = ref.watch(currentLocalDateProvider);
    final isDayOpened = ref.watch(todayOpenedProvider).asData?.value ?? false;
    final todayTasks =
        ref.watch(todayTasksProvider).asData?.value ?? const <TaskWithDetails>[];
    final analytics = ref.watch(taskAnalyticsProvider).asData?.value;
    final goals =
        ref.watch(activeGoalsProvider).asData?.value ?? const <GoalDetails>[];
    final habits =
        ref.watch(activeHabitsProvider).asData?.value ?? const <HabitWithStats>[];
    final notes = ref.watch(recentNotesProvider).asData?.value ?? const <Note>[];
    final widgetsConfig =
        ref.watch(dashboardWidgetsProvider).asData?.value ?? const <DashboardWidget>[];

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;
    final now = DateTime.now();
    final greeting = _greetingForHour(now.hour);
    final formattedDate = DateFormat('EEE, MMM d').format(now);

    final visibleWidgets = widgetsConfig.where((w) => w.isVisible).toList();

    return Stack(
      children: [
        const AtmosphericMountainBackdrop(height: 300),
        SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: LifeOsSpacing.desktopMaxContentWidth,
              ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  LifeOsSpacing.screenMargin,
                  topPadding > 0 ? 8 : 16,
                  LifeOsSpacing.screenMargin,
                  bottomReserve,
                ),
                children: [
                  // Top App Bar
                  Row(
                    children: [
                      if (!layout.usesSidebarNavigation) ...[
                        const LifeOsLogoMark(size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Life OS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTypography.sectionTitle.copyWith(
                              fontSize: 20,
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                      ] else
                        Expanded(
                          child: Text(
                            'Command Center',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTypography.sectionTitle.copyWith(
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: LucideIcons.search,
                        tooltip: 'Global Search (Ctrl+K)',
                        onPressed: () => context.push('/search'),
                      ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          LifeOsGlassIconButton(
                            icon: LucideIcons.bell,
                            tooltip: 'Notifications',
                            onPressed: () => context.push('/notifications'),
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              right: 2,
                              top: 2,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: theme.accent,
                                  border: Border.all(
                                    color: theme.surface,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: LucideIcons.slidersHorizontal,
                        tooltip: 'Customize Dashboard',
                        onPressed: () => _openCustomizeSheet(context),
                      ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: theme.isDark
                            ? LucideIcons.sunMedium
                            : LucideIcons.moon,
                        tooltip: 'Toggle Light / Dark',
                        onPressed: () => ref
                            .read(settingsServiceProvider)
                            .setThemeMode(
                              theme.isDark ? ThemeMode.light : ThemeMode.dark,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // Hero Greeting
                  Text(
                    greeting,
                    style: LifeOsTypography.cardTitle.copyWith(
                      fontWeight: FontWeight.w400,
                      color: theme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    settings.effectiveGreetingName,
                    style: LifeOsTypography.largeTitle.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formattedDate,
                    style: LifeOsTypography.secondary.copyWith(
                      color: theme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // Customizable widgets rendered in persisted gridOrder & colSpan
                  ..._buildOrderedDashboardWidgets(
                    context: context,
                    visibleWidgets: visibleWidgets,
                    today: today,
                    isDayOpened: isDayOpened,
                    todayTasks: todayTasks,
                    analytics: analytics,
                    goals: goals,
                    habits: habits,
                    notes: notes,
                    unreadCount: unreadCount,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildOrderedDashboardWidgets({
    required BuildContext context,
    required List<DashboardWidget> visibleWidgets,
    required LocalDate today,
    required bool isDayOpened,
    required List<TaskWithDetails> todayTasks,
    required TaskAnalyticsBundle? analytics,
    required List<GoalDetails> goals,
    required List<HabitWithStats> habits,
    required List<Note> notes,
    required int unreadCount,
  }) {
    final specs = visibleWidgets.isNotEmpty
        ? visibleWidgets
            .map((w) => (w.widgetType, w.colSpan))
            .toList(growable: false)
        : const <(String, int)>[
            ('quick_shortcuts', 2),
            ('today_tasks', 2),
            ('goals_summary', 1),
            ('habits_summary', 1),
            ('focus_session', 2),
            ('recent_notes', 1),
            ('important_reminders', 1),
          ];

    final out = <Widget>[];
    var i = 0;
    while (i < specs.length) {
      final (type, colSpan) = specs[i];
      if (colSpan == 1 && i + 1 < specs.length && specs[i + 1].$2 == 1) {
        final left = _buildSingleDashboardWidget(
          context: context,
          widgetType: type,
          today: today,
          isDayOpened: isDayOpened,
          todayTasks: todayTasks,
          analytics: analytics,
          goals: goals,
          habits: habits,
          notes: notes,
          unreadCount: unreadCount,
        );
        final right = _buildSingleDashboardWidget(
          context: context,
          widgetType: specs[i + 1].$1,
          today: today,
          isDayOpened: isDayOpened,
          todayTasks: todayTasks,
          analytics: analytics,
          goals: goals,
          habits: habits,
          notes: notes,
          unreadCount: unreadCount,
        );
        if (left != null && right != null) {
          out.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: left),
                const SizedBox(width: LifeOsSpacing.md),
                Expanded(child: right),
              ],
            ),
          );
          out.add(const SizedBox(height: LifeOsSpacing.cardPadding));
          i += 2;
          continue;
        }
      }

      final single = _buildSingleDashboardWidget(
        context: context,
        widgetType: type,
        today: today,
        isDayOpened: isDayOpened,
        todayTasks: todayTasks,
        analytics: analytics,
        goals: goals,
        habits: habits,
        notes: notes,
        unreadCount: unreadCount,
      );
      if (single != null) {
        out.add(single);
        out.add(
          SizedBox(
            height: type == 'quick_shortcuts'
                ? LifeOsSpacing.sectionGap
                : LifeOsSpacing.cardPadding,
          ),
        );
      }
      i += 1;
    }
    return out;
  }

  Widget? _buildSingleDashboardWidget({
    required BuildContext context,
    required String widgetType,
    required LocalDate today,
    required bool isDayOpened,
    required List<TaskWithDetails> todayTasks,
    required TaskAnalyticsBundle? analytics,
    required List<GoalDetails> goals,
    required List<HabitWithStats> habits,
    required List<Note> notes,
    required int unreadCount,
  }) {
    final theme = context.lifeOs;
    return switch (widgetType) {
      'quick_shortcuts' => Row(
          children: [
            Expanded(
              child: LifeOsShortcutTile(
                icon: LucideIcons.squareCheck,
                iconColor: theme.accent,
                label: 'Tasks',
                onTap: () => context.go('/tasks'),
              ),
            ),
            const SizedBox(width: LifeOsSpacing.md),
            Expanded(
              child: LifeOsShortcutTile(
                icon: LucideIcons.target,
                label: 'Goals',
                onTap: () => context.go('/goals'),
              ),
            ),
            const SizedBox(width: LifeOsSpacing.md),
            Expanded(
              child: LifeOsShortcutTile(
                icon: LucideIcons.activity,
                iconColor: theme.cyan,
                label: 'Habits',
                onTap: () => context.go('/habits'),
              ),
            ),
            const SizedBox(width: LifeOsSpacing.md),
            Expanded(
              child: LifeOsShortcutTile(
                icon: LucideIcons.clapperboard,
                label: 'Studio',
                onTap: () => context.go('/studio'),
              ),
            ),
          ],
        ),
      'today_tasks' => _TodaySummaryCard(
          today: today,
          isDayOpened: isDayOpened,
          tasks: todayTasks,
          recurringStats: analytics?.todayRecurring,
          onOpenToday: () => ref.read(taskRepositoryProvider).openDay(today),
          onOpenTasksScreen: () => context.go('/tasks'),
          onToggleTask: (item) => _toggleTask(context, item, today),
        ),
      'goals_summary' => _GoalsCompactCard(
          goals: goals,
          onTap: () => context.go('/goals'),
        ),
      'habits_summary' => _HabitsCompactCard(
          habits: habits,
          onTap: () => context.go('/habits'),
        ),
      'focus_session' => LifeOsCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: theme.accentSoft,
                  borderRadius: LifeOsRadii.smallControlRadius,
                ),
                child: Icon(
                  _focusRunning ? LucideIcons.pause : LucideIcons.play,
                  size: 20,
                  color: theme.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Focus Session',
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    Text(
                      _activeFocusSessionId != null
                          ? '${_formatClock(_remainingSeconds)} remaining · Deep work'
                          : 'Deep work · $_plannedMinutes min',
                      style: LifeOsTypography.secondary.copyWith(
                        color: theme.textSecondary,
                        fontFeatures: LifeOsTypography.tabularFigures,
                      ),
                    ),
                  ],
                ),
              ),
              if (_activeFocusSessionId != null) ...[
                LifeOsGlassIconButton(
                  icon: LucideIcons.check,
                  iconColor: theme.emerald,
                  tooltip: 'Complete Focus Session',
                  onPressed: _finishFocusEarly,
                ),
                const SizedBox(width: 8),
              ],
              LifeOsGlassIconButton(
                icon: _focusRunning ? LucideIcons.pause : LucideIcons.play,
                tooltip: _focusRunning
                    ? 'Pause Focus Session'
                    : 'Start Focus Session',
                onPressed: _toggleFocusSession,
              ),
            ],
          ),
        ),
      'content_overview' => LifeOsCard(
          onTap: () => context.go('/studio'),
          semanticLabel: 'Content Studio',
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: theme.accentSoft,
                  borderRadius: LifeOsRadii.smallControlRadius,
                ),
                child: Icon(
                  LucideIcons.clapperboard,
                  size: 20,
                  color: theme.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Content Studio',
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    Builder(
                      builder: (context) {
                        final channels = ref
                                .watch(activeChannelsProvider)
                                .asData
                                ?.value ??
                            const <Channel>[];
                        final scripts = ref
                                .watch(allContentScriptsProvider)
                                .asData
                                ?.value ??
                            const <ContentScriptWithMeta>[];
                        final inLibrary = scripts
                            .where((s) => s.isInActiveContentLibrary)
                            .length;
                        final published = scripts
                            .where((s) => s.isVideoPublished)
                            .length;
                        return Text(
                          '${channels.length} channels · $inLibrary ready in Library · $published published',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: theme.textTertiary,
              ),
            ],
          ),
        ),
      'recent_notes' => LifeOsCard(
          onTap: () => context.go('/notes'),
          semanticLabel: 'Quick Notes',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.zap, size: 18, color: theme.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Notes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (notes.isEmpty)
                Text(
                  'Tap to capture or browse notes',
                  style: LifeOsTypography.secondary
                      .copyWith(color: theme.textSecondary),
                )
              else
                for (final note in notes.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      note.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
              const SizedBox(height: 8),
              LifeOsSecondaryButton(
                label: 'Quick Note',
                icon: LucideIcons.plus,
                expanded: true,
                onPressed: () => showQuickNoteSheet(context),
              ),
            ],
          ),
        ),
      'important_reminders' => LifeOsCard(
          onTap: () => context.push('/notifications'),
          semanticLabel: 'Reminders',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.bell, size: 18, color: theme.textPrimary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Reminders',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$unreadCount',
                style: LifeOsTypography.metric(color: theme.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                unreadCount == 1
                    ? 'unread offline reminder'
                    : 'unread offline reminders',
                style: LifeOsTypography.secondary
                    .copyWith(color: theme.textSecondary),
              ),
            ],
          ),
        ),
      _ => null,
    };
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

  void _openCustomizeSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _CustomizeDashboardSheet(),
    );
  }

  static String _greetingForHour(int hour) {
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  static String _formatClock(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard({
    required this.today,
    required this.isDayOpened,
    required this.tasks,
    required this.recurringStats,
    required this.onOpenToday,
    required this.onOpenTasksScreen,
    required this.onToggleTask,
  });

  final LocalDate today;
  final bool isDayOpened;
  final List<TaskWithDetails> tasks;
  final RecurringTaskStats? recurringStats;
  final VoidCallback onOpenToday;
  final VoidCallback onOpenTasksScreen;
  final ValueChanged<TaskWithDetails> onToggleTask;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final recDone = recurringStats?.completedCount ?? 0;
    final recTotal = recurringStats?.totalCount ?? 0;
    final recProgress = recurringStats?.completionRate ?? 0.0;

    return LifeOsCard(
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
                      'Today',
                      style: LifeOsTypography.sectionTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      !isDayOpened
                          ? 'Open Today to load recurring & carried tasks'
                          : '$recDone of $recTotal recurring tasks completed',
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: LifeOsSpacing.md),
              LifeOsProgressRing(progress: recProgress),
            ],
          ),
          const SizedBox(height: LifeOsSpacing.cardPadding),
          if (!isDayOpened)
            LifeOsPrimaryButton(
              label: 'Open Today',
              icon: LucideIcons.play,
              expanded: true,
              onPressed: onOpenToday,
            )
          else if (tasks.isEmpty)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'No tasks scheduled for today yet.',
                    style: LifeOsTypography.secondary
                        .copyWith(color: theme.textSecondary),
                  ),
                ),
                LifeOsSecondaryButton(
                  label: 'Manage',
                  onPressed: onOpenTasksScreen,
                ),
              ],
            )
          else ...[
            for (var i = 0; i < tasks.take(4).length; i++) ...[
              if (i > 0) const Divider(),
              Row(
                children: [
                  LifeOsCheckbox(
                    value: tasks[i].task.isCompleted,
                    semanticLabel: tasks[i].task.title,
                    onChanged: (_) => onToggleTask(tasks[i]),
                  ),
                  Expanded(
                    child: LifeOsPressable(
                      onTap: onOpenTasksScreen,
                      child: Text(
                        tasks[i].task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LifeOsTypography.bodyMedium.copyWith(
                          color: tasks[i].task.isCompleted
                              ? theme.textSecondary
                              : theme.textPrimary,
                          decoration: tasks[i].task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LifeOsPriorityBadge(
                    priority: _parsePriority(tasks[i].task.priority),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: theme.textTertiary,
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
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

class _GoalsCompactCard extends StatelessWidget {
  const _GoalsCompactCard({
    required this.goals,
    required this.onTap,
  });

  final List<GoalDetails> goals;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final avgPct = goals.isEmpty
        ? 0.0
        : goals.fold<double>(0.0, (s, g) => s + g.goal.cachedProgressPct) /
            goals.length;

    return LifeOsCard(
      onTap: onTap,
      semanticLabel: 'Goals',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.target, size: 18, color: theme.textPrimary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Goals',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LifeOsTypography.cardTitle
                      .copyWith(color: theme.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${goals.length} active',
            style: LifeOsTypography.secondary
                .copyWith(color: theme.textSecondary),
          ),
          const SizedBox(height: 10),
          Text(
            '${avgPct.round()}%',
            style: LifeOsTypography.metric(color: theme.textPrimary),
          ),
          const SizedBox(height: 8),
          LifeOsProgressBar(
            progress: avgPct / 100.0,
            activeColor: theme.emerald,
          ),
        ],
      ),
    );
  }
}

class _HabitsCompactCard extends StatelessWidget {
  const _HabitsCompactCard({
    required this.habits,
    required this.onTap,
  });

  final List<HabitWithStats> habits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final doneCount = habits.where((h) => h.analytics.completedToday).length;
    final ratio = habits.isEmpty ? 0.0 : doneCount / habits.length;

    return LifeOsCard(
      onTap: onTap,
      semanticLabel: 'Habits',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.chartColumnIncreasing,
                size: 18,
                color: theme.textPrimary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Habits',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LifeOsTypography.cardTitle
                      .copyWith(color: theme.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$doneCount of ${habits.length} today',
            style: LifeOsTypography.secondary
                .copyWith(color: theme.textSecondary),
          ),
          const SizedBox(height: 10),
          Text(
            '${(ratio * 100).round()}%',
            style: LifeOsTypography.metric(color: theme.textPrimary),
          ),
          const SizedBox(height: 8),
          LifeOsProgressBar(
            progress: ratio,
            activeColor: theme.accent,
          ),
        ],
      ),
    );
  }
}

class _CustomizeDashboardSheet extends ConsumerWidget {
  const _CustomizeDashboardSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final widgets =
        ref.watch(dashboardWidgetsProvider).asData?.value ?? const <DashboardWidget>[];
    final repo = ref.read(dashboardRepositoryProvider);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: LiquidGlassSurface(
        variant: LiquidGlassVariant.overlay,
        borderRadius: LifeOsRadii.mainCardRadius,
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Customize Dashboard',
                      style: LifeOsTypography.sectionTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                  LifeOsSecondaryButton(
                    label: 'Restore Default',
                    onPressed: () => repo.restoreDefaultLayout(),
                  ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),
              for (var i = 0; i < widgets.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widgets[i].title,
                          style: LifeOsTypography.bodyMedium
                              .copyWith(color: theme.textPrimary),
                        ),
                      ),
                      IconButton(
                        tooltip: widgets[i].colSpan == 1
                            ? 'Expand to full width'
                            : 'Compact half width',
                        onPressed: () => repo.setWidgetColSpan(
                          widgets[i].id,
                          widgets[i].colSpan == 1 ? 2 : 1,
                        ),
                        icon: Icon(
                          widgets[i].colSpan == 1
                              ? LucideIcons.maximize2
                              : LucideIcons.minimize2,
                          size: 16,
                          color: theme.textSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Move up',
                        onPressed: i == 0
                            ? null
                            : () => repo.reorderWidget(widgets[i].id, -1),
                        icon: Icon(
                          LucideIcons.chevronUp,
                          size: 18,
                          color: theme.textSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Move down',
                        onPressed: i == widgets.length - 1
                            ? null
                            : () => repo.reorderWidget(widgets[i].id, 1),
                        icon: Icon(
                          LucideIcons.chevronDown,
                          size: 18,
                          color: theme.textSecondary,
                        ),
                      ),
                      LifeOsSwitch(
                        value: widgets[i].isVisible,
                        semanticLabel: 'Show ${widgets[i].title}',
                        onChanged: (v) =>
                            repo.setWidgetVisibility(widgets[i].id, v),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
