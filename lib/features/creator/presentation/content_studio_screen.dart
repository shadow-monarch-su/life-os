import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../notes/data/note_repository.dart';
import '../../notes/presentation/quick_note_sheet.dart';
import '../creator_providers.dart';
import '../data/content_studio_repository.dart';

enum _StudioTab { library, titles, scripts, channels, pipeline }

/// Offline-first Content Studio unifying Dynamic Channels, Titles (Gallery &
/// List), Scripts, Active & Archive Content Library, and Configurable Pipeline
/// (Section 5E).
class ContentStudioScreen extends ConsumerStatefulWidget {
  const ContentStudioScreen({super.key});

  @override
  ConsumerState<ContentStudioScreen> createState() =>
      _ContentStudioScreenState();
}

class _ContentStudioScreenState extends ConsumerState<ContentStudioScreen> {
  _StudioTab _tab = _StudioTab.library;
  String? _selectedChannelId;
  bool _titlesGalleryMode = true;
  bool _showArchiveLibrary = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(contentStudioRepositoryProvider);
    final activeChannels =
        ref.watch(activeChannelsProvider).asData?.value ?? const <Channel>[];
    final allChannels =
        ref.watch(allChannelsProvider).asData?.value ?? const <Channel>[];
    final stages = ref.watch(pipelineStagesProvider).asData?.value ??
        const <ContentPipelineStage>[];
    final routedTitleNotes =
        ref.watch(routedTitleNotesProvider).asData?.value ?? const <Note>[];
    final routedScriptNotes =
        ref.watch(routedScriptNotesProvider).asData?.value ?? const <Note>[];

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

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
                      'Content Studio',
                      style: LifeOsTypography.largeTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                  LifeOsSecondaryButton(
                    label: _primaryActionLabel(),
                    icon: LucideIcons.plus,
                    onPressed: () =>
                        _handlePrimaryAction(context, activeChannels, stages),
                  ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // Section Switcher
              LifeOsSegmentedControl<_StudioTab>(
                selected: _tab,
                onChanged: (v) => setState(() => _tab = v),
                segments: const [
                  LifeOsSegment(value: _StudioTab.library, label: 'Library'),
                  LifeOsSegment(value: _StudioTab.titles, label: 'Titles'),
                  LifeOsSegment(value: _StudioTab.scripts, label: 'Scripts'),
                  LifeOsSegment(value: _StudioTab.channels, label: 'Channels'),
                  LifeOsSegment(value: _StudioTab.pipeline, label: 'Pipeline'),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // Dynamic Channel Filter Bar (Library, Titles, Scripts)
              if (_tab == _StudioTab.library ||
                  _tab == _StudioTab.titles ||
                  _tab == _StudioTab.scripts) ...[
                if (activeChannels.isEmpty)
                  LifeOsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Add your first channel',
                          style: LifeOsTypography.cardTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Channels are 100% dynamic — add as many YouTube or content channels as you run and every title, script, and gallery filter adapts immediately.',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        ),
                        const SizedBox(height: LifeOsSpacing.md),
                        LifeOsPrimaryButton(
                          label: 'Add Channel',
                          icon: LucideIcons.plus,
                          expanded: true,
                          onPressed: () => _openCreateChannelDialog(context),
                        ),
                      ],
                    ),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        LifeOsFilterChip(
                          label: 'All Channels',
                          selected: _selectedChannelId == null,
                          onTap: () =>
                              setState(() => _selectedChannelId = null),
                        ),
                        const SizedBox(width: 8),
                        for (final ch in activeChannels) ...[
                          LifeOsFilterChip(
                            label: ch.name,
                            selected: _selectedChannelId == ch.id,
                            onTap: () =>
                                setState(() => _selectedChannelId = ch.id),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                const SizedBox(height: LifeOsSpacing.md),
              ],

              // Active Tab Content
              if (_tab == _StudioTab.library)
                _buildLibrarySection(context, repo)
              else if (_tab == _StudioTab.titles)
                _buildTitlesSection(
                  context,
                  repo,
                  activeChannels,
                  stages,
                  routedTitleNotes,
                )
              else if (_tab == _StudioTab.scripts)
                _buildScriptsSection(
                  context,
                  repo,
                  activeChannels,
                  stages,
                  routedScriptNotes,
                )
              else if (_tab == _StudioTab.channels)
                _buildChannelsSection(context, repo, allChannels)
              else
                _buildPipelineSection(context, repo, stages),
            ],
          ),
        ),
      ),
    );
  }

  String _primaryActionLabel() {
    return switch (_tab) {
      _StudioTab.library || _StudioTab.scripts => 'New Script',
      _StudioTab.titles => 'New Title',
      _StudioTab.channels => 'New Channel',
      _StudioTab.pipeline => 'Add Stage',
    };
  }

  Future<void> _handlePrimaryAction(
    BuildContext context,
    List<Channel> activeChannels,
    List<ContentPipelineStage> stages,
  ) async {
    if (_tab == _StudioTab.channels) {
      await _openCreateChannelDialog(context);
      return;
    }
    if (_tab == _StudioTab.pipeline) {
      await _openAddStageDialog(context);
      return;
    }
    if (activeChannels.isEmpty) {
      await _openCreateChannelDialog(context);
      return;
    }
    if (_tab == _StudioTab.titles) {
      await _openCreateTitleDialog(context, activeChannels);
    } else {
      await _openCreateScriptDialog(context, activeChannels, stages);
    }
  }

  // ---------------------------------------------------------------------------
  // 1. Content Library (Completed Scripts -> Published Archive)
  // ---------------------------------------------------------------------------

  Widget _buildLibrarySection(
    BuildContext context,
    ContentStudioRepository repo,
  ) {
    final theme = context.lifeOs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LifeOsSegmentedControl<bool>(
          selected: _showArchiveLibrary,
          onChanged: (v) => setState(() => _showArchiveLibrary = v),
          segments: const [
            LifeOsSegment(value: false, label: 'Active Library'),
            LifeOsSegment(value: true, label: 'Archive Library'),
          ],
        ),
        const SizedBox(height: LifeOsSpacing.md),
        StreamBuilder<List<ContentScriptWithMeta>>(
          stream: repo.watchScripts(channelId: _selectedChannelId),
          builder: (context, snapshot) {
            final all = snapshot.data ?? const <ContentScriptWithMeta>[];
            final items = all
                .where(
                  (s) => _showArchiveLibrary
                      ? s.isInArchivedContentLibrary
                      : s.isInActiveContentLibrary,
                )
                .toList();

            if (items.isEmpty) {
              return LifeOsCard(
                child: Column(
                  children: [
                    Icon(
                      LucideIcons.clapperboard,
                      size: 32,
                      color: theme.textTertiary,
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    Text(
                      _showArchiveLibrary
                          ? 'No published videos in Archive Content Library'
                          : 'No completed scripts awaiting video production',
                      style: LifeOsTypography.cardTitle
                          .copyWith(color: theme.textPrimary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _showArchiveLibrary
                          ? 'Once a completed script’s video is marked Published, it moves here automatically.'
                          : 'Mark any script as Complete and it automatically appears here until its video is published.',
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
                for (final item in items)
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
                                  item.script.scriptTitle,
                                  style: LifeOsTypography.cardTitle
                                      .copyWith(color: theme.textPrimary),
                                ),
                              ),
                              LifeOsPriorityBadge(
                                priority: _parsePriority(item.script.priority),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${item.channel.name} · Stage: ${item.stage?.name ?? item.script.videoStatus}',
                            style: LifeOsTypography.caption
                                .copyWith(color: theme.accent),
                          ),
                          if (item.script.bodyMarkdown.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              item.script.bodyMarkdown,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textSecondary),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (!_showArchiveLibrary)
                                LifeOsPrimaryButton(
                                  label: 'Mark Video Published',
                                  icon: LucideIcons.circleCheck,
                                  onPressed: () =>
                                      repo.markVideoPublished(item.script.id),
                                )
                              else
                                LifeOsSecondaryButton(
                                  label: 'Restore to Active',
                                  icon: LucideIcons.rotateCcw,
                                  onPressed: () => repo
                                      .restoreToActiveLibrary(item.script.id),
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
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Titles (Gallery & List Views + Routed Quick Notes)
  // ---------------------------------------------------------------------------

  Widget _buildTitlesSection(
    BuildContext context,
    ContentStudioRepository repo,
    List<Channel> channels,
    List<ContentPipelineStage> stages,
    List<Note> routedTitleNotes,
  ) {
    final theme = context.lifeOs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Quick Note Inbox routed to Titles
        if (routedTitleNotes.isNotEmpty) ...[
          LifeOsCard(
            isSecondary: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick Notes Routed to Titles (${routedTitleNotes.length})',
                  style: LifeOsTypography.caption.copyWith(
                    color: theme.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final note in routedTitleNotes.take(4))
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
                        if (channels.isNotEmpty)
                          LifeOsSecondaryButton(
                            label: 'Promote',
                            icon: LucideIcons.arrowUpRight,
                            onPressed: () async {
                              await repo.createTitle(
                                channelId: _selectedChannelId ?? channels.first.id,
                                title: note.title,
                                notesSummary: note.bodyMarkdown,
                                sourceNoteId: note.id,
                              );
                            },
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: LifeOsSpacing.md),
        ],

        Row(
          children: [
            LifeOsFilterChip(
              label: 'Gallery',
              leadingIcon: LucideIcons.layoutGrid,
              selected: _titlesGalleryMode,
              onTap: () => setState(() => _titlesGalleryMode = true),
            ),
            const SizedBox(width: 8),
            LifeOsFilterChip(
              label: 'List',
              leadingIcon: LucideIcons.list,
              selected: !_titlesGalleryMode,
              onTap: () => setState(() => _titlesGalleryMode = false),
            ),
            const Spacer(),
            LifeOsSecondaryButton(
              label: 'Quick Title Note',
              icon: LucideIcons.zap,
              onPressed: () => showQuickNoteSheet(
                context,
                initialDestination: NoteDestination.title,
              ),
            ),
          ],
        ),
        const SizedBox(height: LifeOsSpacing.md),

        StreamBuilder<List<ContentTitleWithChannel>>(
          stream: repo.watchTitles(channelId: _selectedChannelId),
          builder: (context, snapshot) {
            final titles = snapshot.data ?? const <ContentTitleWithChannel>[];
            if (titles.isEmpty) {
              return LifeOsCard(
                child: Text(
                  'No video titles yet for this selection. Add a Title or capture a Quick Note routed to Title.',
                  style: LifeOsTypography.secondary
                      .copyWith(color: theme.textSecondary),
                ),
              );
            }

            if (_titlesGalleryMode) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 720 ? 2 : 1;
                  return Wrap(
                    spacing: LifeOsSpacing.md,
                    runSpacing: LifeOsSpacing.md,
                    children: [
                      for (final item in titles)
                        SizedBox(
                          width: cols == 2
                              ? (constraints.maxWidth - LifeOsSpacing.md) / 2
                              : constraints.maxWidth,
                          child: _TitleCard(
                            item: item,
                            onToggleScriptDone: (done) => repo.updateTitle(
                              titleId: item.title.id,
                              isScriptDone: done,
                            ),
                            onStartScript: () => _startScriptFromTitle(
                              context,
                              item,
                              stages,
                            ),
                            onTrash: () => repo.moveTitleToTrash(item.title.id),
                          ),
                        ),
                    ],
                  );
                },
              );
            }

            return Column(
              children: [
                for (final item in titles)
                  Padding(
                    padding: const EdgeInsets.only(bottom: LifeOsSpacing.sm),
                    child: _TitleCard(
                      item: item,
                      onToggleScriptDone: (done) => repo.updateTitle(
                        titleId: item.title.id,
                        isScriptDone: done,
                      ),
                      onStartScript: () =>
                          _startScriptFromTitle(context, item, stages),
                      onTrash: () => repo.moveTitleToTrash(item.title.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Scripts (Draft / Complete + Stage Selector + Attachments + Quick Notes)
  // ---------------------------------------------------------------------------

  Widget _buildScriptsSection(
    BuildContext context,
    ContentStudioRepository repo,
    List<Channel> channels,
    List<ContentPipelineStage> stages,
    List<Note> routedScriptNotes,
  ) {
    final theme = context.lifeOs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (routedScriptNotes.isNotEmpty) ...[
          LifeOsCard(
            isSecondary: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick Notes Routed to Scripts (${routedScriptNotes.length})',
                  style: LifeOsTypography.caption.copyWith(
                    color: theme.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final note in routedScriptNotes.take(4))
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
                        if (channels.isNotEmpty)
                          LifeOsSecondaryButton(
                            label: 'Promote',
                            icon: LucideIcons.arrowUpRight,
                            onPressed: () => repo.createScript(
                              channelId: _selectedChannelId ?? channels.first.id,
                              scriptTitle: note.title,
                              bodyMarkdown: note.bodyMarkdown,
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

        Align(
          alignment: Alignment.centerRight,
          child: LifeOsSecondaryButton(
            label: 'Quick Script Note',
            icon: LucideIcons.zap,
            onPressed: () => showQuickNoteSheet(
              context,
              initialDestination: NoteDestination.script,
            ),
          ),
        ),
        const SizedBox(height: LifeOsSpacing.md),

        StreamBuilder<List<ContentScriptWithMeta>>(
          stream: repo.watchScripts(channelId: _selectedChannelId),
          builder: (context, snapshot) {
            final scripts = (snapshot.data ?? const <ContentScriptWithMeta>[])
                .where((s) => s.script.archivedAt == null)
                .toList();
            if (scripts.isEmpty) {
              return LifeOsCard(
                child: Text(
                  'No active scripts yet. Create a Script or start one from a Title.',
                  style: LifeOsTypography.secondary
                      .copyWith(color: theme.textSecondary),
                ),
              );
            }

            return Column(
              children: [
                for (final item in scripts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: LifeOsSpacing.md),
                    child: _ScriptCard(
                      item: item,
                      stages: stages,
                      onToggleComplete: () => repo.updateScript(
                        scriptId: item.script.id,
                        scriptStatus:
                            item.isScriptComplete ? 'draft' : 'complete',
                      ),
                      onChangeStage: (stageId) => repo.updateScript(
                        scriptId: item.script.id,
                        pipelineStageId: stageId,
                      ),
                      onAttachNoteFile: () =>
                          _attachTextDocumentToScript(context, item.script),
                      onTrash: () => repo.moveScriptToTrash(item.script.id),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Dynamic Channels Manager
  // ---------------------------------------------------------------------------

  Widget _buildChannelsSection(
    BuildContext context,
    ContentStudioRepository repo,
    List<Channel> channels,
  ) {
    final theme = context.lifeOs;
    if (channels.isEmpty) {
      return LifeOsCard(
        child: Text(
          'No channels created yet. Tap New Channel to add your first channel.',
          style: LifeOsTypography.secondary.copyWith(color: theme.textSecondary),
        ),
      );
    }

    return Column(
      children: [
        for (final ch in channels)
          Padding(
            padding: const EdgeInsets.only(bottom: LifeOsSpacing.md),
            child: LifeOsCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ch.name,
                          style: LifeOsTypography.cardTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                        Text(
                          '${ch.handle.isNotEmpty ? '${ch.handle} · ' : ''}${ch.niche.isNotEmpty ? ch.niche : 'General'}${ch.archivedAt != null ? ' · Archived' : ''}',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  LifeOsSecondaryButton(
                    label: ch.archivedAt == null ? 'Archive' : 'Restore',
                    icon: LucideIcons.archive,
                    onPressed: () => repo.archiveChannel(
                      ch.id,
                      archive: ch.archivedAt == null,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. Configurable Production Pipeline
  // ---------------------------------------------------------------------------

  Widget _buildPipelineSection(
    BuildContext context,
    ContentStudioRepository repo,
    List<ContentPipelineStage> stages,
  ) {
    final theme = context.lifeOs;
    return LifeOsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Production Pipeline Stages',
            style: LifeOsTypography.sectionTitle
                .copyWith(color: theme.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            'Customize, add, or reorder stages matching your production workflow.',
            style:
                LifeOsTypography.secondary.copyWith(color: theme.textSecondary),
          ),
          const SizedBox(height: LifeOsSpacing.md),
          for (var i = 0; i < stages.length; i++) ...[
            if (i > 0) const Divider(),
            Row(
              children: [
                Text(
                  '${i + 1}.',
                  style: LifeOsTypography.caption.copyWith(
                    color: theme.accent,
                    fontFeatures: LifeOsTypography.tabularFigures,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    stages[i].name,
                    style: LifeOsTypography.bodyMedium
                        .copyWith(color: theme.textPrimary),
                  ),
                ),
                if (stages[i].isTerminalPublished)
                  Text(
                    'Archives Video',
                    style: LifeOsTypography.caption
                        .copyWith(color: theme.emerald),
                  ),
                IconButton(
                  tooltip: 'Move stage up',
                  onPressed: i == 0
                      ? null
                      : () => repo.reorderPipelineStage(stages[i].id, -1),
                  icon: Icon(
                    LucideIcons.chevronUp,
                    size: 18,
                    color: theme.textSecondary,
                  ),
                ),
                IconButton(
                  tooltip: 'Move stage down',
                  onPressed: i == stages.length - 1
                      ? null
                      : () => repo.reorderPipelineStage(stages[i].id, 1),
                  icon: Icon(
                    LucideIcons.chevronDown,
                    size: 18,
                    color: theme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Dialogs
  // ---------------------------------------------------------------------------

  Future<void> _openCreateChannelDialog(BuildContext context) async {
    final res = await showDialog<(String, String, String)>(
      context: context,
      builder: (_) => const _CreateChannelDialog(),
    );
    if (res == null) return;
    await ref.read(contentStudioRepositoryProvider).createChannel(
          name: res.$1,
          handle: res.$2,
          niche: res.$3,
        );
  }

  Future<void> _openCreateTitleDialog(
    BuildContext context,
    List<Channel> channels,
  ) async {
    final res = await showDialog<(String, String, String, String)>(
      context: context,
      builder: (_) => _CreateTitleDialog(
        channels: channels,
        initialChannelId: _selectedChannelId ?? channels.first.id,
      ),
    );
    if (res == null) return;
    await ref.read(contentStudioRepositoryProvider).createTitle(
          channelId: res.$1,
          title: res.$2,
          priority: res.$3,
          notesSummary: res.$4,
        );
  }

  Future<void> _openCreateScriptDialog(
    BuildContext context,
    List<Channel> channels,
    List<ContentPipelineStage> stages,
  ) async {
    final res =
        await showDialog<(String, String, String, String, String, String)>(
      context: context,
      builder: (_) => _CreateScriptDialog(
        channels: channels,
        initialChannelId: _selectedChannelId ?? channels.first.id,
      ),
    );
    if (res == null) return;
    await ref.read(contentStudioRepositoryProvider).createScript(
          channelId: res.$1,
          scriptTitle: res.$2,
          priority: res.$3,
          scriptStatus: res.$4,
          bodyMarkdown: res.$5,
          sourceDescriptions: res.$6,
          pipelineStageId:
              stages.isNotEmpty ? stages.first.id : 'stage_script',
        );
  }

  Future<void> _startScriptFromTitle(
    BuildContext context,
    ContentTitleWithChannel item,
    List<ContentPipelineStage> stages,
  ) async {
    await ref.read(contentStudioRepositoryProvider).createScript(
          channelId: item.channel.id,
          linkedTitleId: item.title.id,
          scriptTitle: item.title.title,
          priority: item.title.priority,
          scriptStatus: 'draft',
          bodyMarkdown: item.title.notesSummary,
          pipelineStageId: 'stage_script',
        );
    setState(() => _tab = _StudioTab.scripts);
  }

  Future<void> _attachTextDocumentToScript(
    BuildContext context,
    ContentScript script,
  ) async {
    final res = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _AttachDocDialog(),
    );
    if (res == null) return;
    await ref.read(attachmentServiceProvider).saveBytes(
          entityType: 'content_script',
          entityId: script.id,
          fileName: res.$1,
          bytes: utf8.encode(res.$2),
          mimeType: 'text/markdown',
        );
  }

  Future<void> _openAddStageDialog(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddStageDialog(),
    );
    if (name == null || name.trim().isEmpty) return;
    await ref
        .read(contentStudioRepositoryProvider)
        .addPipelineStage(name: name.trim());
  }

  static LifeOsPriority _parsePriority(String raw) {
    return switch (raw) {
      'high' => LifeOsPriority.high,
      'low' => LifeOsPriority.low,
      _ => LifeOsPriority.medium,
    };
  }
}

class _TitleCard extends StatelessWidget {
  const _TitleCard({
    required this.item,
    required this.onToggleScriptDone,
    required this.onStartScript,
    required this.onTrash,
  });

  final ContentTitleWithChannel item;
  final ValueChanged<bool> onToggleScriptDone;
  final VoidCallback onStartScript;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return LifeOsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.title.title,
                  style: LifeOsTypography.cardTitle
                      .copyWith(color: theme.textPrimary),
                ),
              ),
              LifeOsPriorityBadge(
                priority: switch (item.title.priority) {
                  'high' => LifeOsPriority.high,
                  'low' => LifeOsPriority.low,
                  _ => LifeOsPriority.medium,
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${item.channel.name} · ${item.title.isScriptDone ? 'Script Done' : 'Needs Script'}',
            style: LifeOsTypography.caption.copyWith(
              color: item.title.isScriptDone ? theme.emerald : theme.accent,
            ),
          ),
          if (item.title.notesSummary.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              item.title.notesSummary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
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
                label: 'Start Script',
                icon: LucideIcons.filePen,
                onPressed: onStartScript,
              ),
              LifeOsSecondaryButton(
                label: item.title.isScriptDone ? 'Unmark Script' : 'Script Done',
                icon: LucideIcons.check,
                onPressed: () => onToggleScriptDone(!item.title.isScriptDone),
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

class _ScriptCard extends ConsumerWidget {
  const _ScriptCard({
    required this.item,
    required this.stages,
    required this.onToggleComplete,
    required this.onChangeStage,
    required this.onAttachNoteFile,
    required this.onTrash,
  });

  final ContentScriptWithMeta item;
  final List<ContentPipelineStage> stages;
  final VoidCallback onToggleComplete;
  final ValueChanged<String> onChangeStage;
  final VoidCallback onAttachNoteFile;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final attachmentsStream = ref
        .watch(attachmentServiceProvider)
        .watchForEntity(entityType: 'content_script', entityId: item.script.id);

    return LifeOsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.script.scriptTitle,
                  style: LifeOsTypography.cardTitle
                      .copyWith(color: theme.textPrimary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: item.isScriptComplete
                      ? theme.emerald.withValues(alpha: 0.16)
                      : theme.accentSoft,
                  borderRadius: LifeOsRadii.pillRadius,
                ),
                child: Text(
                  item.isScriptComplete ? 'Complete' : 'Draft',
                  style: LifeOsTypography.caption.copyWith(
                    color: item.isScriptComplete ? theme.emerald : theme.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${item.channel.name} · Stage: ${item.stage?.name ?? 'Script'}',
            style:
                LifeOsTypography.caption.copyWith(color: theme.textSecondary),
          ),
          if (item.script.bodyMarkdown.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.script.bodyMarkdown,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: LifeOsTypography.body.copyWith(color: theme.textPrimary),
            ),
          ],
          if (item.script.sourceDescriptions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Sources: ${item.script.sourceDescriptions}',
              style: LifeOsTypography.caption
                  .copyWith(color: theme.textSecondary),
            ),
          ],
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
          const SizedBox(height: 10),
          if (stages.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: stages.any((s) => s.id == item.script.pipelineStageId)
                  ? item.script.pipelineStageId
                  : stages.first.id,
              decoration: const InputDecoration(labelText: 'Pipeline Stage'),
              items: [
                for (final s in stages)
                  DropdownMenuItem(value: s.id, child: Text(s.name)),
              ],
              onChanged: (v) {
                if (v != null) onChangeStage(v);
              },
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              LifeOsPrimaryButton(
                label: item.isScriptComplete ? 'Mark Draft' : 'Mark Complete',
                icon: LucideIcons.check,
                onPressed: onToggleComplete,
              ),
              LifeOsSecondaryButton(
                label: 'Attach Doc',
                icon: LucideIcons.paperclip,
                onPressed: onAttachNoteFile,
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

class _CreateChannelDialog extends StatefulWidget {
  const _CreateChannelDialog();

  @override
  State<_CreateChannelDialog> createState() => _CreateChannelDialogState();
}

class _CreateChannelDialogState extends State<_CreateChannelDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _handleCtrl = TextEditingController();
  final TextEditingController _nicheCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _nicheCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Channel'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Channel name'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _handleCtrl,
            decoration: const InputDecoration(hintText: 'Handle (optional)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nicheCtrl,
            decoration: const InputDecoration(hintText: 'Niche / topic'),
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
            Navigator.of(context).pop((
              _nameCtrl.text.trim(),
              _handleCtrl.text.trim(),
              _nicheCtrl.text.trim(),
            ));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _CreateTitleDialog extends StatefulWidget {
  const _CreateTitleDialog({
    required this.channels,
    required this.initialChannelId,
  });

  final List<Channel> channels;
  final String initialChannelId;

  @override
  State<_CreateTitleDialog> createState() => _CreateTitleDialogState();
}

class _CreateTitleDialogState extends State<_CreateTitleDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  late String _channelId;
  String _priority = 'medium';

  @override
  void initState() {
    super.initState();
    _channelId = widget.initialChannelId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Video Title'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _channelId,
              decoration: const InputDecoration(labelText: 'Channel'),
              items: [
                for (final ch in widget.channels)
                  DropdownMenuItem(value: ch.id, child: Text(ch.name)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _channelId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Video title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(hintText: 'Angle / notes'),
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
            Navigator.of(context).pop((
              _channelId,
              _titleCtrl.text.trim(),
              _priority,
              _notesCtrl.text.trim(),
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _CreateScriptDialog extends StatefulWidget {
  const _CreateScriptDialog({
    required this.channels,
    required this.initialChannelId,
  });

  final List<Channel> channels;
  final String initialChannelId;

  @override
  State<_CreateScriptDialog> createState() => _CreateScriptDialogState();
}

class _CreateScriptDialogState extends State<_CreateScriptDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();
  final TextEditingController _sourcesCtrl = TextEditingController();
  late String _channelId;
  String _priority = 'medium';
  String _status = 'draft';

  @override
  void initState() {
    super.initState();
    _channelId = widget.initialChannelId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _sourcesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Script'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _channelId,
              decoration: const InputDecoration(labelText: 'Channel'),
              items: [
                for (final ch in widget.channels)
                  DropdownMenuItem(value: ch.id, child: Text(ch.name)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _channelId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Script title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _bodyCtrl,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(hintText: 'Script body / outline'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _sourcesCtrl,
              decoration: const InputDecoration(hintText: 'Sources / citations'),
            ),
            const SizedBox(height: 12),
            LifeOsSegmentedControl<String>(
              selected: _status,
              onChanged: (v) => setState(() => _status = v),
              segments: const [
                LifeOsSegment(value: 'draft', label: 'Draft'),
                LifeOsSegment(value: 'complete', label: 'Complete'),
              ],
            ),
            const SizedBox(height: 10),
            LifeOsSegmentedControl<String>(
              selected: _priority,
              onChanged: (v) => setState(() => _priority = v),
              segments: const [
                LifeOsSegment(value: 'high', label: 'High'),
                LifeOsSegment(value: 'medium', label: 'Medium'),
                LifeOsSegment(value: 'low', label: 'Low'),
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
            if (_titleCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop((
              _channelId,
              _titleCtrl.text.trim(),
              _priority,
              _status,
              _bodyCtrl.text,
              _sourcesCtrl.text.trim(),
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AttachDocDialog extends StatefulWidget {
  const _AttachDocDialog();

  @override
  State<_AttachDocDialog> createState() => _AttachDocDialogState();
}

class _AttachDocDialogState extends State<_AttachDocDialog> {
  final TextEditingController _nameCtrl = TextEditingController(text: 'notes.md');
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
      title: const Text('Attach Document'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(hintText: 'Filename (e.g. research.md)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bodyCtrl,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(hintText: 'Document content'),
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

class _AddStageDialog extends StatefulWidget {
  const _AddStageDialog();

  @override
  State<_AddStageDialog> createState() => _AddStageDialogState();
}

class _AddStageDialogState extends State<_AddStageDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Pipeline Stage'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Stage name (e.g. B-Roll)'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
