import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/search/global_search_service.dart';

/// Offline SQLite FTS5 Global Search screen searching across built-in modules,
/// custom section fields, tags, and archived items.
class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key});

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  String? _selectedModule;
  bool _includeArchived = false;
  List<GlobalSearchHit> _results = const [];
  bool _loading = false;

  static const List<(String?, String)> _moduleFilters = [
    (null, 'All'),
    ('tasks', 'Tasks'),
    ('goals', 'Goals'),
    ('notes', 'Notes'),
    ('content_studio', 'Studio'),
    ('prompt_library', 'Prompts'),
    ('custom_sections', 'Custom'),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(_runSearch);
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    setState(() => _loading = true);
    try {
      final hits = await ref.read(globalSearchServiceProvider).search(
            GlobalSearchQuery(
              text: _queryController.text,
              module: _selectedModule,
              includeArchived: _includeArchived,
            ),
          );
      if (!mounted) return;
      setState(() => _results = hits);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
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
            child: ListView(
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
                        'Global Search',
                        style: LifeOsTypography.largeTitle.copyWith(
                          color: theme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: LifeOsSpacing.cardPadding),

                // FTS5 Query Field
                TextField(
                  controller: _queryController,
                  autofocus: false,
                  onChanged: (_) => _runSearch(),
                  decoration: InputDecoration(
                    hintText: 'Search titles, notes, custom fields, or tags…',
                    prefixIcon: Icon(
                      LucideIcons.search,
                      size: 18,
                      color: theme.textSecondary,
                    ),
                    suffixIcon: _queryController.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _queryController.clear();
                              _runSearch();
                            },
                            icon: Icon(
                              LucideIcons.x,
                              size: 18,
                              color: theme.textSecondary,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),

                // Module Filter Pills
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (modKey, label) in _moduleFilters) ...[
                        LifeOsFilterChip(
                          label: label,
                          selected: _selectedModule == modKey,
                          onTap: () {
                            setState(() => _selectedModule = modKey);
                            _runSearch();
                          },
                        ),
                        const SizedBox(width: LifeOsSpacing.sm),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),

                // Include Archived toggle
                LifeOsCard(
                  isSecondary: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: LifeOsSpacing.cardPadding,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Include Archived Records',
                          style: LifeOsTypography.secondary.copyWith(
                            color: theme.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      LifeOsSwitch(
                        value: _includeArchived,
                        semanticLabel: 'Include Archived Records',
                        onChanged: (v) {
                          setState(() => _includeArchived = v);
                          _runSearch();
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.sectionGap),

                if (_loading)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Searching local FTS5 index…',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      ),
                    ),
                  )
                else if (_results.isEmpty)
                  LifeOsCard(
                    child: Column(
                      children: [
                        Icon(
                          LucideIcons.search,
                          size: 32,
                          color: theme.textTertiary,
                        ),
                        const SizedBox(height: LifeOsSpacing.md),
                        Text(
                          _queryController.text.trim().isEmpty
                              ? 'Your offline FTS5 index is ready'
                              : 'No matching local records found',
                          style: LifeOsTypography.cardTitle
                              .copyWith(color: theme.textPrimary),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Every task, goal, note, script, prompt, and custom section record created in Phases 5–7 indexes here automatically.',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  for (final hit in _results)
                    Padding(
                      padding: const EdgeInsets.only(bottom: LifeOsSpacing.md),
                      child: LifeOsCard(
                        isSecondary: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    hit.title,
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
                                    hit.isArchived
                                        ? '${hit.module} · Archived'
                                        : hit.module,
                                    style: LifeOsTypography.caption
                                        .copyWith(color: theme.accent),
                                  ),
                                ),
                              ],
                            ),
                            if (hit.bodySnippet.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                hit.bodySnippet,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: LifeOsTypography.secondary
                                    .copyWith(color: theme.textSecondary),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
