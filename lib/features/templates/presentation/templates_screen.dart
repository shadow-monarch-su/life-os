import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../advanced/advanced_providers.dart';
import '../../creator/creator_providers.dart';
import '../../productivity/productivity_providers.dart';

/// Offline Universal Template Library screen (Section 6 — GLB-09).
class TemplatesScreen extends ConsumerStatefulWidget {
  const TemplatesScreen({super.key});

  @override
  ConsumerState<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends ConsumerState<TemplatesScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(templateRepositoryProvider);
    final today = ref.watch(currentLocalDateProvider);

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'Template Library',
          style: LifeOsTypography.sectionTitle.copyWith(color: theme.textPrimary),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: LifeOsSecondaryButton(
              label: 'New Template',
              icon: LucideIcons.plus,
              onPressed: () => _openCreateTemplateDialog(context),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: StreamBuilder<List<Template>>(
            stream: repo.watchTemplates(archivedOnly: _showArchived),
            builder: (context, snapshot) {
              final items = snapshot.data ?? const <Template>[];
              return ListView(
                padding: const EdgeInsets.all(LifeOsSpacing.screenMargin),
                children: [
                  LifeOsSegmentedControl<bool>(
                    selected: _showArchived,
                    onChanged: (v) => setState(() => _showArchived = v),
                    segments: const [
                      LifeOsSegment(value: false, label: 'Active'),
                      LifeOsSegment(value: true, label: 'Archived'),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),
                  if (items.isEmpty)
                    LifeOsCard(
                      child: Text(
                        _showArchived
                            ? 'No archived templates.'
                            : 'Save reusable starting blueprints for Tasks, Goals, Notes, Prompts, or Custom Sections. Applying a template creates an independent copy.',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      ),
                    )
                  else
                    for (final tpl in items)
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
                                    child: Text(
                                      tpl.name,
                                      style: LifeOsTypography.cardTitle
                                          .copyWith(color: theme.textPrimary),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.accentSoft,
                                      borderRadius: LifeOsRadii.pillRadius,
                                    ),
                                    child: Text(
                                      tpl.targetModule,
                                      style: LifeOsTypography.caption
                                          .copyWith(color: theme.accent),
                                    ),
                                  ),
                                ],
                              ),
                              if (tpl.description.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  tpl.description,
                                  style: LifeOsTypography.secondary
                                      .copyWith(color: theme.textSecondary),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (!_showArchived)
                                    LifeOsPrimaryButton(
                                      label: 'Use Template',
                                      icon: LucideIcons.play,
                                      onPressed: () async {
                                        await repo.applyTemplate(
                                          template: tpl,
                                          taskRepo:
                                              ref.read(taskRepositoryProvider),
                                          goalRepo:
                                              ref.read(goalRepositoryProvider),
                                          noteRepo:
                                              ref.read(noteRepositoryProvider),
                                          promptRepo: ref
                                              .read(promptRepositoryProvider),
                                          customSectionRepo: ref.read(
                                            customSectionRepositoryProvider,
                                          ),
                                          targetDate: today,
                                        );
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.maybeOf(context)
                                            ?.showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Created new ${tpl.targetModule} item from "${tpl.name}".',
                                            ),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      },
                                    ),
                                  LifeOsSecondaryButton(
                                    label: 'Duplicate',
                                    icon: LucideIcons.copyPlus,
                                    onPressed: () =>
                                        repo.duplicateTemplate(tpl),
                                  ),
                                  LifeOsSecondaryButton(
                                    label:
                                        _showArchived ? 'Restore' : 'Archive',
                                    icon: LucideIcons.archive,
                                    onPressed: () => repo.archiveTemplate(
                                      tpl.id,
                                      archive: !_showArchived,
                                    ),
                                  ),
                                  LifeOsSecondaryButton(
                                    label: 'Trash',
                                    icon: LucideIcons.trash2,
                                    onPressed: () => repo.moveToTrash(tpl.id),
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

  Future<void> _openCreateTemplateDialog(BuildContext context) async {
    final res = await showDialog<(String, String, String, String)>(
      context: context,
      builder: (_) => const _CreateTemplateDialog(),
    );
    if (res == null) return;
    await ref.read(templateRepositoryProvider).createTemplate(
          name: res.$1,
          targetModule: res.$2,
          description: res.$3,
          payload: {'title': res.$1, 'body': res.$4, 'description': res.$4},
        );
  }
}

class _CreateTemplateDialog extends StatefulWidget {
  const _CreateTemplateDialog();

  @override
  State<_CreateTemplateDialog> createState() => _CreateTemplateDialogState();
}

class _CreateTemplateDialogState extends State<_CreateTemplateDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();
  String _module = 'tasks';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Reusable Template'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Template name'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _module,
              decoration: const InputDecoration(labelText: 'Target Module'),
              items: const [
                DropdownMenuItem(value: 'tasks', child: Text('Tasks')),
                DropdownMenuItem(value: 'goals', child: Text('Goals')),
                DropdownMenuItem(value: 'notes', child: Text('Notes')),
                DropdownMenuItem(
                  value: 'prompt_library',
                  child: Text('Prompt Library'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _module = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(hintText: 'Short description'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _bodyCtrl,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Default body / checklist / prompt text',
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
              _module,
              _descCtrl.text.trim(),
              _bodyCtrl.text.trim(),
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
