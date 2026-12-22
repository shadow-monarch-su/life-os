import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../advanced/advanced_providers.dart';
import '../data/automation_repository.dart';

/// Offline No-Code Automation Builder screen (`Trigger -> Conditions -> Actions`)
/// with enable/disable, manual test trigger, loop-prevention audit, and run log
/// (Section 6 — GLB-08).
class AutomationsScreen extends ConsumerWidget {
  const AutomationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final repo = ref.watch(automationRepositoryProvider);

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'Automations',
          style: LifeOsTypography.sectionTitle.copyWith(color: theme.textPrimary),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: LifeOsSecondaryButton(
              label: 'New Rule',
              icon: LucideIcons.plus,
              onPressed: () => _openCreateRuleDialog(context, ref),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: ListView(
            padding: const EdgeInsets.all(LifeOsSpacing.screenMargin),
            children: [
              StreamBuilder<List<AutomationRule>>(
                stream: repo.watchRules(),
                builder: (context, snapshot) {
                  final rules = snapshot.data ?? const <AutomationRule>[];
                  if (rules.isEmpty) {
                    return LifeOsCard(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.workflow,
                            size: 32,
                            color: theme.textTertiary,
                          ),
                          const SizedBox(height: LifeOsSpacing.md),
                          Text(
                            'No offline automation rules yet',
                            style: LifeOsTypography.cardTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Chain local triggers, conditions, and actions with automatic loop protection and execution history.',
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
                      for (final rule in rules)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: LifeOsSpacing.md),
                          child: LifeOsCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            rule.name,
                                            style: LifeOsTypography.cardTitle
                                                .copyWith(
                                              color: theme.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            'Trigger: ${rule.triggerType}',
                                            style: LifeOsTypography.caption
                                                .copyWith(color: theme.accent),
                                          ),
                                        ],
                                      ),
                                    ),
                                    LifeOsSwitch(
                                      value: rule.isEnabled,
                                      semanticLabel: 'Enable ${rule.name}',
                                      onChanged: (v) =>
                                          repo.setRuleEnabled(rule.id, v),
                                    ),
                                  ],
                                ),
                                if (rule.description.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    rule.description,
                                    style: LifeOsTypography.secondary
                                        .copyWith(color: theme.textSecondary),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    LifeOsSecondaryButton(
                                      label: 'Test Run',
                                      icon: LucideIcons.play,
                                      onPressed: () => repo.dispatchEvent(
                                        AutomationEvent(
                                          triggerType: rule.triggerType,
                                          entityId: 'manual_test_${rule.id}',
                                          payload: {'title': rule.name},
                                        ),
                                      ),
                                    ),
                                    LifeOsSecondaryButton(
                                      label: 'Trash',
                                      icon: LucideIcons.trash2,
                                      onPressed: () =>
                                          repo.moveRuleToTrash(rule.id),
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
              const SizedBox(height: LifeOsSpacing.sectionGap),
              Text(
                'RECENT EXECUTION HISTORY',
                style: LifeOsTypography.caption.copyWith(
                  color: theme.textTertiary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              StreamBuilder<List<AutomationRun>>(
                stream: repo.watchRecentRuns(),
                builder: (context, snapshot) {
                  final runs = snapshot.data ?? const <AutomationRun>[];
                  if (runs.isEmpty) {
                    return LifeOsCard(
                      isSecondary: true,
                      child: Text(
                        'No automation runs logged yet.',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      ),
                    );
                  }
                  return LifeOsCard(
                    isSecondary: true,
                    child: Column(
                      children: [
                        for (var i = 0; i < runs.length; i++) ...[
                          if (i > 0) const Divider(),
                          Row(
                            children: [
                              Icon(
                                runs[i].status == 'success'
                                    ? LucideIcons.circleCheck
                                    : LucideIcons.alertTriangle,
                                size: 16,
                                color: runs[i].status == 'success'
                                    ? theme.emerald
                                    : theme.amber,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${runs[i].status}: ${runs[i].details}',
                                  style: LifeOsTypography.secondary
                                      .copyWith(color: theme.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateRuleDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final res = await showDialog<(String, String, String, String)>(
      context: context,
      builder: (_) => const _CreateRuleDialog(),
    );
    if (res == null) return;
    await ref.read(automationRepositoryProvider).createRule(
      name: res.$1,
      triggerType: res.$2,
      actions: [
        {'type': res.$3, 'title': res.$4},
      ],
    );
  }
}

class _CreateRuleDialog extends StatefulWidget {
  const _CreateRuleDialog();

  @override
  State<_CreateRuleDialog> createState() => _CreateRuleDialogState();
}

class _CreateRuleDialogState extends State<_CreateRuleDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _actionTitleCtrl =
      TextEditingController(text: 'Follow up on {{title}}');
  String _trigger = 'script_completed';
  String _action = 'create_task';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _actionTitleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Offline Automation'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Rule name'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _trigger,
              decoration: const InputDecoration(labelText: 'When (Trigger)'),
              items: const [
                DropdownMenuItem(
                  value: 'script_completed',
                  child: Text('Script Marked Complete'),
                ),
                DropdownMenuItem(
                  value: 'task_completed',
                  child: Text('Task Completed'),
                ),
                DropdownMenuItem(
                  value: 'note_created',
                  child: Text('Quick Note Captured'),
                ),
                DropdownMenuItem(
                  value: 'watchlist_completed',
                  child: Text('Watchlist Item Completed'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _trigger = v);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _action,
              decoration: const InputDecoration(labelText: 'Then (Action)'),
              items: const [
                DropdownMenuItem(
                  value: 'create_task',
                  child: Text('Create Task'),
                ),
                DropdownMenuItem(
                  value: 'create_notification',
                  child: Text('Create Offline Reminder'),
                ),
                DropdownMenuItem(
                  value: 'create_note',
                  child: Text('Create Note'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _action = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _actionTitleCtrl,
              decoration: const InputDecoration(
                labelText: 'Action Title (supports {{title}})',
              ),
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
              _trigger,
              _action,
              _actionTitleCtrl.text.trim(),
            ));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
