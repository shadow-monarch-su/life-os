import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../productivity/productivity_providers.dart';
import '../data/note_repository.dart';

/// Opens the global Liquid Glass Quick Note sheet from anywhere in Life OS.
///
/// Captures a note directly into Central Notes AND routes it to the selected
/// destination (`General Notes`, `Script`, `Title`, `Prompt`, `Custom Section`).
Future<Note?> showQuickNoteSheet(
  BuildContext context, {
  NoteDestination initialDestination = NoteDestination.general,
}) {
  return showModalBottomSheet<Note>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _QuickNoteSheet(initialDestination: initialDestination),
  );
}

class _QuickNoteSheet extends ConsumerStatefulWidget {
  const _QuickNoteSheet({required this.initialDestination});

  final NoteDestination initialDestination;

  @override
  ConsumerState<_QuickNoteSheet> createState() => _QuickNoteSheetState();
}

class _QuickNoteSheetState extends ConsumerState<_QuickNoteSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();
  final TextEditingController _categoryCtrl = TextEditingController();
  late NoteDestination _destination;
  final Set<String> _selectedTagIds = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _destination = widget.initialDestination;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _categoryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final tagsStream = ref.watch(tagsServiceProvider).watchTags();

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, viewInsets.bottom + 16),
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
                  Icon(LucideIcons.zap, size: 20, color: theme.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Quick Note',
                      style: LifeOsTypography.sectionTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                  LifeOsGlassIconButton(
                    icon: LucideIcons.x,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              Text(
                'Route destination (also appears in Central Notes)',
                style: LifeOsTypography.caption
                    .copyWith(color: theme.textSecondary),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final dest in NoteDestination.values)
                    LifeOsFilterChip(
                      label: dest.label,
                      selected: _destination == dest,
                      onTap: () => setState(() => _destination = dest),
                    ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              TextField(
                controller: _titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Title (optional — derived from note if empty)',
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              TextField(
                controller: _bodyCtrl,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  hintText: 'Write idea, script hook, title draft, or note…',
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              TextField(
                controller: _categoryCtrl,
                decoration: const InputDecoration(
                  hintText: 'Category (e.g. youtube, personal, research)',
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),

              StreamBuilder<List<Tag>>(
                stream: tagsStream,
                builder: (context, snapshot) {
                  final tags = snapshot.data ?? const <Tag>[];
                  if (tags.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tags',
                        style: LifeOsTypography.caption
                            .copyWith(color: theme.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tag in tags)
                            LifeOsFilterChip(
                              label: tag.name,
                              leadingIcon: LucideIcons.tag,
                              selected: _selectedTagIds.contains(tag.id),
                              onTap: () {
                                setState(() {
                                  if (_selectedTagIds.contains(tag.id)) {
                                    _selectedTagIds.remove(tag.id);
                                  } else {
                                    _selectedTagIds.add(tag.id);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: LifeOsSpacing.md),
                    ],
                  );
                },
              ),

              const SizedBox(height: LifeOsSpacing.sm),
              LifeOsPrimaryButton(
                label: _saving ? 'Saving…' : 'Save Quick Note',
                icon: LucideIcons.check,
                expanded: true,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty && _bodyCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Enter a title or note body to save.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final today = ref.read(currentLocalDateProvider);
      final note = await ref.read(noteRepositoryProvider).createNote(
            title: _titleCtrl.text,
            bodyMarkdown: _bodyCtrl.text,
            category: _categoryCtrl.text.trim().isEmpty
                ? 'general'
                : _categoryCtrl.text.trim(),
            destination: _destination,
            noteDate: today,
            tagIds: _selectedTagIds.toList(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(note);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
