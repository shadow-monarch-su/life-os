import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../productivity/productivity_providers.dart';
import '../data/note_repository.dart';
import 'quick_note_sheet.dart';

/// Live offline Central Notes screen showing every Quick Note alongside
/// combined multi-filters (text + destination + tag + archived) and one-tap
/// conversion into Tasks or Goals.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  NoteDestination? _destinationFilter;
  String? _tagIdFilter;
  bool _includeArchived = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(noteRepositoryProvider);
    final tagsStream = ref.watch(tagsServiceProvider).watchTags();
    final today = ref.watch(currentLocalDateProvider);
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    final filter = NoteFilter(
      searchText: _searchCtrl.text,
      destination: _destinationFilter,
      tagId: _tagIdFilter,
      includeArchived: _includeArchived,
    );

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: StreamBuilder<List<Note>>(
            stream: repo.watchNotes(filter),
            builder: (context, snapshot) {
              final notes = snapshot.data ?? const <Note>[];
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
                          'Notes',
                          style: LifeOsTypography.largeTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                      ),
                      LifeOsSecondaryButton(
                        label: 'Quick Note',
                        icon: LucideIcons.zap,
                        onPressed: () => showQuickNoteSheet(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Filter notes by title, content, or category…',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 18,
                        color: theme.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  // Destination Filter Chips
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        LifeOsFilterChip(
                          label: 'All Destinations',
                          selected: _destinationFilter == null,
                          onTap: () => setState(() => _destinationFilter = null),
                        ),
                        const SizedBox(width: 8),
                        for (final dest in NoteDestination.values) ...[
                          LifeOsFilterChip(
                            label: dest.label,
                            selected: _destinationFilter == dest,
                            onTap: () =>
                                setState(() => _destinationFilter = dest),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.sm),

                  // Tag Filter Chips (combinable with Destination + Search!)
                  StreamBuilder<List<Tag>>(
                    stream: tagsStream,
                    builder: (context, tagSnap) {
                      final tags = tagSnap.data ?? const <Tag>[];
                      if (tags.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: LifeOsSpacing.sm),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              LifeOsFilterChip(
                                label: 'All Tags',
                                selected: _tagIdFilter == null,
                                onTap: () =>
                                    setState(() => _tagIdFilter = null),
                              ),
                              const SizedBox(width: 8),
                              for (final tag in tags) ...[
                                LifeOsFilterChip(
                                  label: tag.name,
                                  leadingIcon: LucideIcons.tag,
                                  selected: _tagIdFilter == tag.id,
                                  onTap: () =>
                                      setState(() => _tagIdFilter = tag.id),
                                ),
                                const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),

                  LifeOsCard(
                    isSecondary: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: LifeOsSpacing.cardPadding,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Include Archived Notes',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textPrimary),
                          ),
                        ),
                        LifeOsSwitch(
                          value: _includeArchived,
                          semanticLabel: 'Include Archived Notes',
                          onChanged: (v) =>
                              setState(() => _includeArchived = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  if (notes.isEmpty)
                    LifeOsCard(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.fileText,
                            size: 32,
                            color: theme.textTertiary,
                          ),
                          const SizedBox(height: LifeOsSpacing.md),
                          Text(
                            'No matching notes',
                            style: LifeOsTypography.cardTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Every Quick Note captured from anywhere in Life OS is collected here and routed to its destination.',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    for (final note in notes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: LifeOsSpacing.md),
                        child: LifeOsCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      note.title,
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
                                      NoteDestination.fromString(
                                        note.destinationType,
                                      ).label,
                                      style: LifeOsTypography.caption
                                          .copyWith(color: theme.accent),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${note.noteDate} · ${note.category}${note.archivedAt != null ? ' · Archived' : ''}',
                                style: LifeOsTypography.caption
                                    .copyWith(color: theme.textSecondary),
                              ),
                              if (note.bodyMarkdown.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  note.bodyMarkdown,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTypography.body
                                      .copyWith(color: theme.textPrimary),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  LifeOsSecondaryButton(
                                    label: 'To Task',
                                    icon: LucideIcons.squareCheck,
                                    onPressed: () async {
                                      await repo.convertNoteToTask(
                                        note: note,
                                        taskRepo:
                                            ref.read(taskRepositoryProvider),
                                        dueDate: today,
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.maybeOf(context)
                                          ?.showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Converted note to linked Task.',
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                                  ),
                                  LifeOsSecondaryButton(
                                    label: 'To Goal',
                                    icon: LucideIcons.target,
                                    onPressed: () async {
                                      await repo.convertNoteToGoal(
                                        note: note,
                                        goalRepo:
                                            ref.read(goalRepositoryProvider),
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.maybeOf(context)
                                          ?.showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Converted note to linked Goal.',
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    },
                                  ),
                                  LifeOsSecondaryButton(
                                    label: note.archivedAt == null
                                        ? 'Archive'
                                        : 'Restore',
                                    icon: LucideIcons.archive,
                                    onPressed: () => repo.archiveNote(
                                      note.id,
                                      archive: note.archivedAt == null,
                                    ),
                                  ),
                                  LifeOsSecondaryButton(
                                    label: 'Trash',
                                    icon: LucideIcons.trash2,
                                    onPressed: () => repo.moveToTrash(note.id),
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
}
