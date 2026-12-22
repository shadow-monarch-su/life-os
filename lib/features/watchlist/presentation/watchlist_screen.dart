import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../advanced/advanced_providers.dart';
import '../../productivity/productivity_providers.dart';
import '../data/watchlist_repository.dart';

/// Offline-first Personal Watchlist supporting built-in + custom categories,
/// episode progress tracking, automatic Watchlist Archive, and pinning
/// (Section 5H).
class WatchlistScreen extends ConsumerStatefulWidget {
  const WatchlistScreen({super.key});

  @override
  ConsumerState<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends ConsumerState<WatchlistScreen> {
  String? _selectedCategoryId;
  bool _showArchive = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(watchlistRepositoryProvider);
    final categories = ref.watch(watchlistCategoriesProvider).asData?.value ??
        const <WatchlistCategory>[];
    final pins =
        ref.watch(navigationPinsProvider).asData?.value ?? const <NavigationPin>[];
    final isPinned = pins.any((p) => p.targetId == '/watchlist');

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: StreamBuilder<List<WatchlistEntry>>(
            stream: repo.watchItems(
              categoryId: _selectedCategoryId,
              archivedOnly: _showArchive,
            ),
            builder: (context, snapshot) {
              final items = snapshot.data ?? const <WatchlistEntry>[];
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
                          'Watchlist',
                          style: LifeOsTypography.largeTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                      ),
                      LifeOsGlassIconButton(
                        icon: LucideIcons.pin,
                        iconColor: isPinned ? theme.accent : null,
                        tooltip: isPinned ? 'Unpin Watchlist' : 'Pin Watchlist',
                        onPressed: () => ref
                            .read(dashboardRepositoryProvider)
                            .togglePin(
                              targetType: 'module',
                              targetId: '/watchlist',
                            ),
                      ),
                      const SizedBox(width: 8),
                      LifeOsSecondaryButton(
                        label: 'Add Item',
                        icon: LucideIcons.plus,
                        onPressed: categories.isEmpty
                            ? null
                            : () => _openCreateItemDialog(context, categories),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        LifeOsFilterChip(
                          label: 'All Categories',
                          selected: _selectedCategoryId == null,
                          onTap: () =>
                              setState(() => _selectedCategoryId = null),
                        ),
                        const SizedBox(width: 8),
                        for (final cat in categories) ...[
                          LifeOsFilterChip(
                            label: cat.name,
                            selected: _selectedCategoryId == cat.id,
                            onTap: () =>
                                setState(() => _selectedCategoryId = cat.id),
                          ),
                          const SizedBox(width: 8),
                        ],
                        LifeOsFilterChip(
                          label: '+ Category',
                          selected: false,
                          onTap: () => _openCreateCategoryDialog(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  LifeOsSegmentedControl<bool>(
                    selected: _showArchive,
                    onChanged: (v) => setState(() => _showArchive = v),
                    segments: const [
                      LifeOsSegment(value: false, label: 'Watching / Plan'),
                      LifeOsSegment(value: true, label: 'Watchlist Archive'),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  if (items.isEmpty)
                    LifeOsCard(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.tv,
                            size: 32,
                            color: theme.textTertiary,
                          ),
                          const SizedBox(height: LifeOsSpacing.md),
                          Text(
                            _showArchive
                                ? 'No completed items in Watchlist Archive'
                                : 'Your Watchlist is clear',
                            style: LifeOsTypography.cardTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Track Anime, Movies, Web Series, K-Dramas, Websites, or add custom categories with episode counters.',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    for (final entry in items)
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
                                      entry.item.title,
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
                                      entry.category.name,
                                      style: LifeOsTypography.caption
                                          .copyWith(color: theme.accent),
                                    ),
                                  ),
                                ],
                              ),
                              if (entry.effectiveTotalEpisodes > 0) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Episodes: ${entry.effectiveWatchedEpisodes} / ${entry.effectiveTotalEpisodes} (${entry.remainingEpisodes} left)',
                                        style:
                                            LifeOsTypography.secondary.copyWith(
                                          color: theme.textSecondary,
                                          fontFeatures:
                                              LifeOsTypography.tabularFigures,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${(entry.progressRate * 100).round()}%',
                                      style: LifeOsTypography.caption.copyWith(
                                        color: theme.accent,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                LifeOsProgressBar(
                                  progress: entry.progressRate,
                                  activeColor: theme.emerald,
                                ),
                              ],
                              if (entry.item.notes.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  entry.item.notes,
                                  style: LifeOsTypography.secondary
                                      .copyWith(color: theme.textSecondary),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (!_showArchive &&
                                      entry.effectiveTotalEpisodes > 0)
                                    LifeOsPrimaryButton(
                                      label: '+1 Episode',
                                      icon: LucideIcons.plus,
                                      onPressed: () =>
                                          repo.updateEpisodeProgress(
                                        itemId: entry.item.id,
                                        watchedEpisodes:
                                            entry.effectiveWatchedEpisodes + 1,
                                      ),
                                    ),
                                  LifeOsSecondaryButton(
                                    label: _showArchive
                                        ? 'Restore'
                                        : 'Mark Watched',
                                    icon: _showArchive
                                        ? LucideIcons.rotateCcw
                                        : LucideIcons.circleCheck,
                                    onPressed: () => repo.markWatched(
                                      entry.item.id,
                                      watched: !_showArchive,
                                    ),
                                  ),
                                  LifeOsSecondaryButton(
                                    label: 'Trash',
                                    icon: LucideIcons.trash2,
                                    onPressed: () =>
                                        repo.moveToTrash(entry.item.id),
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

  Future<void> _openCreateCategoryDialog(BuildContext context) async {
    final res = await showDialog<(String, bool)>(
      context: context,
      builder: (_) => const _CreateCategoryDialog(),
    );
    if (res == null) return;
    await ref
        .read(watchlistRepositoryProvider)
        .createCategory(name: res.$1, isEpisodic: res.$2);
  }

  Future<void> _openCreateItemDialog(
    BuildContext context,
    List<WatchlistCategory> categories,
  ) async {
    final res = await showDialog<(String, String, int?, String, String)>(
      context: context,
      builder: (_) => _CreateWatchItemDialog(
        categories: categories,
        initialCategoryId: _selectedCategoryId ?? categories.first.id,
      ),
    );
    if (res == null) return;
    await ref.read(watchlistRepositoryProvider).createItem(
          categoryId: res.$1,
          title: res.$2,
          totalEpisodes: res.$3,
          url: res.$4,
          notes: res.$5,
        );
  }
}

class _CreateCategoryDialog extends StatefulWidget {
  const _CreateCategoryDialog();

  @override
  State<_CreateCategoryDialog> createState() => _CreateCategoryDialogState();
}

class _CreateCategoryDialogState extends State<_CreateCategoryDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  bool _isEpisodic = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Watchlist Category'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Category name'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: Text('Track episodes')),
              LifeOsSwitch(
                value: _isEpisodic,
                onChanged: (v) => setState(() => _isEpisodic = v),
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
          onPressed: () {
            if (_nameCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop((_nameCtrl.text.trim(), _isEpisodic));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _CreateWatchItemDialog extends StatefulWidget {
  const _CreateWatchItemDialog({
    required this.categories,
    required this.initialCategoryId,
  });

  final List<WatchlistCategory> categories;
  final String initialCategoryId;

  @override
  State<_CreateWatchItemDialog> createState() => _CreateWatchItemDialogState();
}

class _CreateWatchItemDialogState extends State<_CreateWatchItemDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _episodesCtrl = TextEditingController();
  final TextEditingController _urlCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  late String _categoryId;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _episodesCtrl.dispose();
    _urlCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Watchlist Item'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in widget.categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _categoryId = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _episodesCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                hintText: 'Total episodes (optional for movies/sites)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(hintText: 'URL (optional)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              decoration: const InputDecoration(hintText: 'Notes (optional)'),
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
              _categoryId,
              _titleCtrl.text.trim(),
              int.tryParse(_episodesCtrl.text.trim()),
              _urlCtrl.text.trim(),
              _notesCtrl.text.trim(),
            ));
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}
