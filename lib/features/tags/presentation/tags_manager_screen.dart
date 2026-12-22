import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';

/// Live offline Tags Manager supporting create, rename, atomic duplicate-safe
/// merge, and soft-delete to 6-month Trash.
class TagsManagerScreen extends ConsumerWidget {
  const TagsManagerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final tagsService = ref.watch(tagsServiceProvider);
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return Scaffold(
      backgroundColor: theme.background,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LifeOsSpacing.desktopMaxContentWidth,
            ),
            child: StreamBuilder<List<Tag>>(
              stream: tagsService.watchTags(),
              builder: (context, snapshot) {
                final tags = snapshot.data ?? const <Tag>[];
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
                        if (Navigator.of(context).canPop()) ...[
                          LifeOsGlassIconButton(
                            icon: LucideIcons.chevronLeft,
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: LifeOsSpacing.md),
                        ],
                        Expanded(
                          child: Text(
                            'Tags',
                            style: LifeOsTypography.largeTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                        ),
                        LifeOsSecondaryButton(
                          label: 'New Tag',
                          icon: LucideIcons.plus,
                          onPressed: () => _showCreateTagDialog(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsSpacing.sectionGap),
                    if (tags.isEmpty)
                      LifeOsCard(
                        child: Column(
                          children: [
                            Icon(
                              LucideIcons.tag,
                              size: 32,
                              color: theme.textTertiary,
                            ),
                            const SizedBox(height: LifeOsSpacing.md),
                            Text(
                              'No tags created yet',
                              style: LifeOsTypography.cardTitle
                                  .copyWith(color: theme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Create global or module-scoped tags to organize tasks, goals, notes, scripts, prompts, and custom sections.',
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      for (final tag in tags)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: LifeOsSpacing.md),
                          child: LifeOsCard(
                            isSecondary: true,
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.tag,
                                  size: 18,
                                  color: theme.accent,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tag.name,
                                        style: LifeOsTypography.cardTitle
                                            .copyWith(color: theme.textPrimary),
                                      ),
                                      Text(
                                        tag.scopeModule == null
                                            ? 'Global tag'
                                            : 'Module: ${tag.scopeModule}',
                                        style: LifeOsTypography.caption
                                            .copyWith(
                                          color: theme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                LifeOsSecondaryButton(
                                  label: 'Rename',
                                  onPressed: () =>
                                      _showRenameDialog(context, ref, tag),
                                ),
                                const SizedBox(width: 8),
                                if (tags.length >= 2) ...[
                                  LifeOsSecondaryButton(
                                    label: 'Merge',
                                    onPressed: () => _showMergeDialog(
                                      context,
                                      ref,
                                      tag,
                                      tags
                                          .where((t) => t.id != tag.id)
                                          .toList(),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                LifeOsGlassIconButton(
                                  icon: LucideIcons.trash2,
                                  iconColor: theme.red,
                                  tooltip: 'Move tag to Trash',
                                  onPressed: () => ref
                                      .read(tagsServiceProvider)
                                      .deleteTag(tag.id),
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
      ),
    );
  }

  Future<void> _showCreateTagDialog(BuildContext context, WidgetRef ref) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => const _TagNameDialog(
        title: 'New Global Tag',
        hintText: 'Tag name',
        confirmLabel: 'Create',
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(tagsServiceProvider).createTag(name: name.trim());
    }
  }

  Future<void> _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    Tag tag,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => _TagNameDialog(
        title: 'Rename Tag',
        hintText: 'New tag name',
        confirmLabel: 'Save',
        initialValue: tag.name,
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await ref
          .read(tagsServiceProvider)
          .renameTag(tagId: tag.id, newName: name.trim());
    }
  }

  Future<void> _showMergeDialog(
    BuildContext context,
    WidgetRef ref,
    Tag source,
    List<Tag> targets,
  ) async {
    final chosen = await showDialog<Tag>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Merge "${source.name}" into…'),
        children: [
          for (final target in targets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(target),
              child: Text(target.name),
            ),
        ],
      ),
    );
    if (chosen != null) {
      await ref.read(tagsServiceProvider).mergeTags(
            sourceTagId: source.id,
            targetTagId: chosen.id,
          );
    }
  }
}

class _TagNameDialog extends StatefulWidget {
  const _TagNameDialog({
    required this.title,
    required this.hintText,
    required this.confirmLabel,
    this.initialValue = '',
  });

  final String title;
  final String hintText;
  final String confirmLabel;
  final String initialValue;

  @override
  State<_TagNameDialog> createState() => _TagNameDialogState();
}

class _TagNameDialogState extends State<_TagNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(hintText: widget.hintText),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
