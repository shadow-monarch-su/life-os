import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../productivity/productivity_providers.dart';
import '../data/goal_repository.dart';
import '../domain/goal_progress_calculator.dart';

/// Live offline Goals module supporting all 4 progress methods (Task-based,
/// Milestone-based, Numeric measurable targets, and Manual progress).
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(goalRepositoryProvider);
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: StreamBuilder<List<GoalDetails>>(
            stream: repo.watchGoals(archivedOnly: _showArchived),
            builder: (context, snapshot) {
              final goals = snapshot.data ?? const <GoalDetails>[];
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
                          'Goals',
                          style: LifeOsTypography.largeTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                      ),
                      LifeOsSecondaryButton(
                        label: 'New Goal',
                        icon: LucideIcons.plus,
                        onPressed: () => _openCreateGoalDialog(context),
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
                  if (goals.isEmpty)
                    LifeOsCard(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.target,
                            size: 32,
                            color: theme.textTertiary,
                          ),
                          const SizedBox(height: LifeOsSpacing.md),
                          Text(
                            _showArchived
                                ? 'No archived goals'
                                : 'No active goals yet',
                            style: LifeOsTypography.cardTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Track goals using linked Tasks, weighted Milestones, Numeric targets, or Manual updates.',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    for (final details in goals)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: LifeOsSpacing.cardPadding),
                        child: _GoalCard(
                          details: details,
                          isArchived: _showArchived,
                          onAddMilestone: () =>
                              _openAddMilestoneDialog(context, details.goal.id),
                          onToggleMilestone: (msId, done) => repo.toggleMilestone(
                            milestoneId: msId,
                            isCompleted: done,
                          ),
                          onLogMeasurement: () =>
                              _openLogMeasurementDialog(context, details),
                          onUpdateManual: (pct) => repo.setManualProgress(
                            goalId: details.goal.id,
                            progressPct: pct,
                          ),
                          onToggleArchive: () => repo.archiveGoal(
                            details.goal.id,
                            archive: !_showArchived,
                          ),
                          onMoveToTrash: () => repo.moveToTrash(details.goal.id),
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

  Future<void> _openCreateGoalDialog(BuildContext context) async {
    final result = await showDialog<_CreateGoalResult>(
      context: context,
      builder: (_) => const _CreateGoalDialog(),
    );
    if (result == null) return;
    await ref.read(goalRepositoryProvider).createGoal(
          name: result.name,
          description: result.description,
          priority: result.priority,
          category: result.category,
          progressMethod: result.method,
          startValue: result.startValue,
          currentValue: result.startValue,
          targetValue: result.targetValue,
          unit: result.unit,
        );
  }

  Future<void> _openAddMilestoneDialog(
    BuildContext context,
    String goalId,
  ) async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _SimpleInputDialog(
        title: 'Add Milestone',
        hintText: 'Milestone title',
        confirmLabel: 'Add',
      ),
    );
    if (title == null || title.trim().isEmpty) return;
    await ref
        .read(goalRepositoryProvider)
        .addMilestone(goalId: goalId, title: title.trim());
  }

  Future<void> _openLogMeasurementDialog(
    BuildContext context,
    GoalDetails details,
  ) async {
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => _SimpleInputDialog(
        title: 'Log ${details.goal.unit.isEmpty ? 'Measurement' : details.goal.unit}',
        hintText: 'Numeric value (target: ${details.goal.targetValue})',
        confirmLabel: 'Save',
      ),
    );
    if (raw == null) return;
    final val = double.tryParse(raw.trim());
    if (val == null) return;
    await ref.read(goalRepositoryProvider).recordMeasurement(
          goalId: details.goal.id,
          value: val,
        );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.details,
    required this.isArchived,
    required this.onAddMilestone,
    required this.onToggleMilestone,
    required this.onLogMeasurement,
    required this.onUpdateManual,
    required this.onToggleArchive,
    required this.onMoveToTrash,
  });

  final GoalDetails details;
  final bool isArchived;
  final VoidCallback onAddMilestone;
  final void Function(String id, bool done) onToggleMilestone;
  final VoidCallback onLogMeasurement;
  final ValueChanged<double> onUpdateManual;
  final VoidCallback onToggleArchive;
  final VoidCallback onMoveToTrash;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final goal = details.goal;
    final method = GoalProgressMethod.fromString(goal.progressMethod);
    final pct = goal.cachedProgressPct;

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
                      goal.name,
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Method: ${method.dbValue} · ${goal.category}',
                      style: LifeOsTypography.caption
                          .copyWith(color: theme.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                '${pct.round()}%',
                style: LifeOsTypography.metric(
                  fontSize: 22,
                  color: theme.emerald,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LifeOsProgressBar(
            progress: pct / 100.0,
            activeColor: theme.emerald,
          ),
          if (goal.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              goal.description,
              style: LifeOsTypography.secondary
                  .copyWith(color: theme.textSecondary),
            ),
          ],
          const SizedBox(height: 12),

          if (method == GoalProgressMethod.tasks)
            Text(
              'Linked tasks: ${details.completedLinkedTasks} of ${details.totalLinkedTasks} completed',
              style: LifeOsTypography.secondary
                  .copyWith(color: theme.textSecondary),
            ),

          if (method == GoalProgressMethod.milestones) ...[
            for (final ms in details.milestones)
              Row(
                children: [
                  LifeOsCheckbox(
                    value: ms.isCompleted,
                    circular: false,
                    semanticLabel: ms.title,
                    onChanged: (v) => onToggleMilestone(ms.id, v),
                  ),
                  Expanded(
                    child: Text(
                      ms.title,
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            LifeOsSecondaryButton(
              label: 'Add Milestone',
              icon: LucideIcons.plus,
              onPressed: onAddMilestone,
            ),
          ],

          if (method == GoalProgressMethod.numeric) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Current: ${goal.currentValue} / Target: ${goal.targetValue} ${goal.unit}',
                    style: LifeOsTypography.secondary
                        .copyWith(color: theme.textPrimary),
                  ),
                ),
                LifeOsSecondaryButton(
                  label: 'Log Value',
                  icon: LucideIcons.plus,
                  onPressed: onLogMeasurement,
                ),
              ],
            ),
          ],

          if (method == GoalProgressMethod.manual)
            Slider(
              value: pct.clamp(0.0, 100.0),
              min: 0,
              max: 100,
              divisions: 20,
              label: '${pct.round()}%',
              onChanged: onUpdateManual,
            ),

          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LifeOsSecondaryButton(
                label: isArchived ? 'Restore' : 'Archive',
                icon: LucideIcons.archive,
                onPressed: onToggleArchive,
              ),
              LifeOsSecondaryButton(
                label: 'Trash',
                icon: LucideIcons.trash2,
                onPressed: onMoveToTrash,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CreateGoalResult {
  const _CreateGoalResult({
    required this.name,
    required this.description,
    required this.priority,
    required this.category,
    required this.method,
    required this.startValue,
    required this.targetValue,
    required this.unit,
  });

  final String name;
  final String description;
  final String priority;
  final String category;
  final GoalProgressMethod method;
  final double startValue;
  final double targetValue;
  final String unit;
}

class _CreateGoalDialog extends StatefulWidget {
  const _CreateGoalDialog();

  @override
  State<_CreateGoalDialog> createState() => _CreateGoalDialogState();
}

class _CreateGoalDialogState extends State<_CreateGoalDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _catCtrl = TextEditingController(text: 'personal');
  final TextEditingController _startCtrl = TextEditingController(text: '0');
  final TextEditingController _targetCtrl = TextEditingController(text: '100');
  final TextEditingController _unitCtrl = TextEditingController();
  GoalProgressMethod _method = GoalProgressMethod.tasks;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _catCtrl.dispose();
    _startCtrl.dispose();
    _targetCtrl.dispose();
    _unitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Goal'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Goal name'),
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
            DropdownButtonFormField<GoalProgressMethod>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Progress Method'),
              items: const [
                DropdownMenuItem(
                  value: GoalProgressMethod.tasks,
                  child: Text('Linked Tasks'),
                ),
                DropdownMenuItem(
                  value: GoalProgressMethod.milestones,
                  child: Text('Milestones'),
                ),
                DropdownMenuItem(
                  value: GoalProgressMethod.numeric,
                  child: Text('Numeric Target'),
                ),
                DropdownMenuItem(
                  value: GoalProgressMethod.manual,
                  child: Text('Manual Slider'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _method = v);
              },
            ),
            if (_method == GoalProgressMethod.numeric) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _startCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Start'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _targetCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Target'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _unitCtrl,
                decoration:
                    const InputDecoration(hintText: 'Unit (e.g. videos, Hz, km)'),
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
            if (_nameCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop(
              _CreateGoalResult(
                name: _nameCtrl.text.trim(),
                description: _descCtrl.text.trim(),
                priority: 'medium',
                category: _catCtrl.text.trim().isEmpty
                    ? 'personal'
                    : _catCtrl.text.trim(),
                method: _method,
                startValue: double.tryParse(_startCtrl.text.trim()) ?? 0,
                targetValue: double.tryParse(_targetCtrl.text.trim()) ?? 100,
                unit: _unitCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _SimpleInputDialog extends StatefulWidget {
  const _SimpleInputDialog({
    required this.title,
    required this.hintText,
    required this.confirmLabel,
  });

  final String title;
  final String hintText;
  final String confirmLabel;

  @override
  State<_SimpleInputDialog> createState() => _SimpleInputDialogState();
}

class _SimpleInputDialogState extends State<_SimpleInputDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: widget.hintText),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
