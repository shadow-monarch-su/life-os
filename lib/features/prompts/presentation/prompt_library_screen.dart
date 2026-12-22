import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../creator/creator_providers.dart';
import '../../notes/data/note_repository.dart';
import '../../notes/presentation/quick_note_sheet.dart';
import '../data/prompt_repository.dart';

/// Offline-first Prompt & Skill Library supporting target AI platforms,
/// one-click copy, duplication, attachments, immutable version history with
/// restore, archive, and Quick Note routing (Section 5G).
class PromptLibraryScreen extends ConsumerStatefulWidget {
  const PromptLibraryScreen({super.key});

  @override
  ConsumerState<PromptLibraryScreen> createState() =>
      _PromptLibraryScreenState();
}

class _PromptLibraryScreenState extends ConsumerState<PromptLibraryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _platformFilter;
  bool _favoritesOnly = false;
  bool _showArchived = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(promptRepositoryProvider);
    final routedPromptNotes =
        ref.watch(routedPromptNotesProvider).asData?.value ?? const <Note>[];
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: StreamBuilder<List<Prompt>>(
            stream: repo.watchPrompts(
              platform: _platformFilter,
              favoritesOnly: _favoritesOnly,
              archivedOnly: _showArchived,
              searchQuery: _searchCtrl.text,
            ),
            builder: (context, snapshot) {
              final prompts = snapshot.data ?? const <Prompt>[];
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
                          'Prompt Library',
                          style: LifeOsTypography.largeTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                      ),
                      LifeOsSecondaryButton(
                        label: 'New Prompt',
                        icon: LucideIcons.plus,
                        onPressed: () => _openPromptDialog(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  if (routedPromptNotes.isNotEmpty) ...[
                    LifeOsCard(
                      isSecondary: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quick Notes Routed to Prompt Library (${routedPromptNotes.length})',
                            style: LifeOsTypography.caption.copyWith(
                              color: theme.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final note in routedPromptNotes.take(4))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      note.title,
                                      style: LifeOsTypography.secondary
                                          .copyWith(color: theme.textPrimary),
                                    ),
                                  ),
                                  LifeOsSecondaryButton(
                                    label: 'Promote',
                                    icon: LucideIcons.arrowUpRight,
                                    onPressed: () => repo.createPrompt(
                                      title: note.title,
                                      mainPrompt: note.bodyMarkdown.isNotEmpty
                                          ? note.bodyMarkdown
                                          : note.title,
                                      sourceNoteId: note.id,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                  ],

                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search prompts, skills, or AI models…',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 18,
                        color: theme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        LifeOsFilterChip(
                          label: 'All Models',
                          selected: _platformFilter == null,
                          onTap: () => setState(() => _platformFilter = null),
                        ),
                        const SizedBox(width: 8),
                        for (final p in PromptPlatforms.builtIn) ...[
                          LifeOsFilterChip(
                            label: PromptPlatforms.label(p),
                            selected: _platformFilter == p,
                            onTap: () => setState(() => _platformFilter = p),
                          ),
                          const SizedBox(width: 8),
                        ],
                        LifeOsFilterChip(
                          label: 'Favorites',
                          leadingIcon: LucideIcons.star,
                          selected: _favoritesOnly,
                          onTap: () =>
                              setState(() => _favoritesOnly = !_favoritesOnly),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  Row(
                    children: [
                      Expanded(
                        child: LifeOsSegmentedControl<bool>(
                          selected: _showArchived,
                          onChanged: (v) => setState(() => _showArchived = v),
                          segments: const [
                            LifeOsSegment(value: false, label: 'Active'),
                            LifeOsSegment(value: true, label: 'Archived'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      LifeOsSecondaryButton(
                        label: 'Quick Note',
                        icon: LucideIcons.zap,
                        onPressed: () => showQuickNoteSheet(
                          context,
                          initialDestination: NoteDestination.prompt,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  if (prompts.isEmpty)
                    LifeOsCard(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.sparkles,
                            size: 32,
                            color: theme.textTertiary,
                          ),
                          const SizedBox(height: LifeOsSpacing.md),
                          Text(
                            _showArchived
                                ? 'No archived prompts'
                                : 'No prompts saved yet',
                            style: LifeOsTypography.cardTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Store reusable AI prompts and skills with instructions, documents, and full version history.',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    for (final prompt in prompts)
                      Padding(
                        padding:
                            const EdgeInsets.only(bottom: LifeOsSpacing.md),
                        child: _PromptCard(
                          prompt: prompt,
                          isArchived: _showArchived,
                          onCopy: () async {
                            await Clipboard.setData(
                              ClipboardData(text: prompt.mainPrompt),
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              const SnackBar(
                                content: Text('Prompt copied to clipboard.'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          onEdit: () =>
                              _openPromptDialog(context, existing: prompt),
                          onVersions: () =>
                              _openVersionsDialog(context, prompt),
                          onDuplicate: () => repo.duplicatePrompt(prompt),
                          onToggleFavorite: () =>
                              repo.toggleFavorite(prompt.id),
                          onAttach: () =>
                              _openAttachDocumentDialog(context, prompt),
                          onToggleArchive: () => repo.archivePrompt(
                            prompt.id,
                            archive: !_showArchived,
                          ),
                          onTrash: () => repo.moveToTrash(prompt.id),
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

  Future<void> _openPromptDialog(
    BuildContext context, {
    Prompt? existing,
  }) async {
    final res = await showDialog<_PromptFormResult>(
      context: context,
      builder: (_) => _PromptFormDialog(existing: existing),
    );
    if (res == null) return;
    final repo = ref.read(promptRepositoryProvider);
    if (existing == null) {
      await repo.createPrompt(
        title: res.title,
        description: res.description,
        purpose: res.purpose,
        instructions: res.instructions,
        mainPrompt: res.mainPrompt,
        targetPlatform: res.targetPlatform,
      );
    } else {
      await repo.updatePrompt(
        promptId: existing.id,
        title: res.title,
        description: res.description,
        purpose: res.purpose,
        instructions: res.instructions,
        mainPrompt: res.mainPrompt,
        targetPlatform: res.targetPlatform,
        changeNote: res.changeNote,
      );
    }
  }

  Future<void> _openVersionsDialog(BuildContext context, Prompt prompt) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _PromptVersionsDialog(prompt: prompt),
    );
  }

  Future<void> _openAttachDocumentDialog(
    BuildContext context,
    Prompt prompt,
  ) async {
    final res = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _AttachPromptDocDialog(),
    );
    if (res == null) return;
    await ref.read(attachmentServiceProvider).saveBytes(
          entityType: 'prompt',
          entityId: prompt.id,
          fileName: res.$1,
          bytes: utf8.encode(res.$2),
          mimeType: 'text/markdown',
        );
  }
}

class _PromptCard extends ConsumerWidget {
  const _PromptCard({
    required this.prompt,
    required this.isArchived,
    required this.onCopy,
    required this.onEdit,
    required this.onVersions,
    required this.onDuplicate,
    required this.onToggleFavorite,
    required this.onAttach,
    required this.onToggleArchive,
    required this.onTrash,
  });

  final Prompt prompt;
  final bool isArchived;
  final VoidCallback onCopy;
  final VoidCallback onEdit;
  final VoidCallback onVersions;
  final VoidCallback onDuplicate;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAttach;
  final VoidCallback onToggleArchive;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final attachmentsStream = ref
        .watch(attachmentServiceProvider)
        .watchForEntity(entityType: 'prompt', entityId: prompt.id);

    return LifeOsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  prompt.title,
                  style: LifeOsTypography.cardTitle
                      .copyWith(color: theme.textPrimary),
                ),
              ),
              IconButton(
                tooltip: prompt.isFavorite ? 'Remove favorite' : 'Favorite',
                onPressed: onToggleFavorite,
                icon: Icon(
                  LucideIcons.star,
                  size: 18,
                  color: prompt.isFavorite ? theme.amber : theme.textTertiary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.accentSoft,
                  borderRadius: LifeOsRadii.pillRadius,
                ),
                child: Text(
                  '${PromptPlatforms.label(prompt.targetPlatform)} · v${prompt.currentVersionNum}',
                  style: LifeOsTypography.caption.copyWith(color: theme.accent),
                ),
              ),
            ],
          ),
          if (prompt.purpose.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Purpose: ${prompt.purpose}',
              style:
                  LifeOsTypography.caption.copyWith(color: theme.textSecondary),
            ),
          ],
          if (prompt.description.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              prompt.description,
              style: LifeOsTypography.secondary
                  .copyWith(color: theme.textSecondary),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.secondarySurface,
              borderRadius: LifeOsRadii.smallControlRadius,
            ),
            child: Text(
              prompt.mainPrompt,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: LifeOsTypography.secondary.copyWith(
                color: theme.textPrimary,
                fontFamily: 'monospace',
              ),
            ),
          ),
          StreamBuilder<List<Attachment>>(
            stream: attachmentsStream,
            builder: (context, snap) {
              final files = snap.data ?? const <Attachment>[];
              if (files.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in files)
                      LifeOsFilterChip(
                        label: f.fileName,
                        leadingIcon: LucideIcons.paperclip,
                        selected: false,
                        onTap: () {},
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LifeOsPrimaryButton(
                label: 'Copy',
                icon: LucideIcons.copy,
                onPressed: onCopy,
              ),
              LifeOsSecondaryButton(
                label: 'Edit',
                icon: LucideIcons.pencil,
                onPressed: onEdit,
              ),
              LifeOsSecondaryButton(
                label: 'Versions (v${prompt.currentVersionNum})',
                icon: LucideIcons.history,
                onPressed: onVersions,
              ),
              LifeOsSecondaryButton(
                label: 'Duplicate',
                icon: LucideIcons.copyPlus,
                onPressed: onDuplicate,
              ),
              LifeOsSecondaryButton(
                label: 'Attach',
                icon: LucideIcons.paperclip,
                onPressed: onAttach,
              ),
              LifeOsSecondaryButton(
                label: isArchived ? 'Restore' : 'Archive',
                icon: LucideIcons.archive,
                onPressed: onToggleArchive,
              ),
              LifeOsSecondaryButton(
                label: 'Trash',
                icon: LucideIcons.trash2,
                onPressed: onTrash,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PromptFormResult {
  const _PromptFormResult({
    required this.title,
    required this.description,
    required this.purpose,
    required this.instructions,
    required this.mainPrompt,
    required this.targetPlatform,
    required this.changeNote,
  });

  final String title;
  final String description;
  final String purpose;
  final String instructions;
  final String mainPrompt;
  final String targetPlatform;
  final String changeNote;
}

class _PromptFormDialog extends StatefulWidget {
  const _PromptFormDialog({this.existing});

  final Prompt? existing;

  @override
  State<_PromptFormDialog> createState() => _PromptFormDialogState();
}

class _PromptFormDialogState extends State<_PromptFormDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _purposeCtrl;
  late final TextEditingController _instCtrl;
  late final TextEditingController _mainCtrl;
  final TextEditingController _changeCtrl = TextEditingController();
  late String _platform;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _purposeCtrl = TextEditingController(text: e?.purpose ?? '');
    _instCtrl = TextEditingController(text: e?.instructions ?? '');
    _mainCtrl = TextEditingController(text: e?.mainPrompt ?? '');
    _platform = e?.targetPlatform ?? PromptPlatforms.universal;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _purposeCtrl.dispose();
    _instCtrl.dispose();
    _mainCtrl.dispose();
    _changeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Prompt (New Version)' : 'New Prompt / Skill'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Prompt title'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: PromptPlatforms.builtIn.contains(_platform)
                  ? _platform
                  : PromptPlatforms.universal,
              decoration: const InputDecoration(labelText: 'Target AI Platform'),
              items: [
                for (final p in PromptPlatforms.builtIn)
                  DropdownMenuItem(
                    value: p,
                    child: Text(PromptPlatforms.label(p)),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _platform = v);
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _purposeCtrl,
              decoration: const InputDecoration(hintText: 'What is this for?'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(hintText: 'Description'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _instCtrl,
              decoration: const InputDecoration(hintText: 'How to use'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _mainCtrl,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(hintText: 'Main prompt text'),
            ),
            if (isEdit) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _changeCtrl,
                decoration: const InputDecoration(
                  hintText: 'Version note (e.g. tightened hook rules)',
                ),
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
            if (_titleCtrl.text.trim().isEmpty || _mainCtrl.text.trim().isEmpty) {
              return;
            }
            Navigator.of(context).pop(
              _PromptFormResult(
                title: _titleCtrl.text.trim(),
                description: _descCtrl.text.trim(),
                purpose: _purposeCtrl.text.trim(),
                instructions: _instCtrl.text.trim(),
                mainPrompt: _mainCtrl.text,
                targetPlatform: _platform,
                changeNote: _changeCtrl.text.trim().isEmpty
                    ? 'Updated prompt'
                    : _changeCtrl.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _PromptVersionsDialog extends ConsumerWidget {
  const _PromptVersionsDialog({required this.prompt});

  final Prompt prompt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final repo = ref.watch(promptRepositoryProvider);

    return AlertDialog(
      title: Text('Version History · ${prompt.title}'),
      content: SizedBox(
        width: 480,
        child: StreamBuilder<List<PromptVersion>>(
          stream: repo.watchVersions(prompt.id),
          builder: (context, snapshot) {
            final versions = snapshot.data ?? const <PromptVersion>[];
            if (versions.isEmpty) {
              return const Text('No saved versions yet.');
            }
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final v in versions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: LifeOsCard(
                        isSecondary: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'v${v.versionNum}',
                                  style: LifeOsTypography.bodyMedium.copyWith(
                                    color: theme.accent,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    v.changeNote,
                                    style: LifeOsTypography.caption
                                        .copyWith(color: theme.textSecondary),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    await repo.restoreVersion(
                                      promptId: prompt.id,
                                      version: v,
                                    );
                                    if (!context.mounted) return;
                                    Navigator.of(context).pop();
                                  },
                                  child: const Text('Restore'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              v.mainPrompt,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _AttachPromptDocDialog extends StatefulWidget {
  const _AttachPromptDocDialog();

  @override
  State<_AttachPromptDocDialog> createState() => _AttachPromptDocDialogState();
}

class _AttachPromptDocDialogState extends State<_AttachPromptDocDialog> {
  final TextEditingController _nameCtrl =
      TextEditingController(text: 'skill-spec.md');
  final TextEditingController _bodyCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Attach Prompt Document'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(hintText: 'Filename'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bodyCtrl,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(hintText: 'Document text'),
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
            if (_nameCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop((_nameCtrl.text.trim(), _bodyCtrl.text));
          },
          child: const Text('Attach'),
        ),
      ],
    );
  }
}
