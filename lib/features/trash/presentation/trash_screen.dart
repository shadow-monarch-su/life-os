import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/trash/trash_service.dart';

/// Unified 6-Month (180-day) Trash manager allowing restoration or confirmed
/// permanent deletion while keeping Archives strictly separate.
class TrashScreen extends ConsumerStatefulWidget {
  const TrashScreen({super.key});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  List<TrashEntry> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ref.read(trashServiceProvider).listTrashedItems();
      if (!mounted) return;
      setState(() => _entries = items);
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
                        'Trash',
                        style: LifeOsTypography.largeTitle
                            .copyWith(color: theme.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Deleted records stay recoverable for 6 months (180 days) before automatic purge. Module Archives are kept separate.',
                  style: LifeOsTypography.secondary
                      .copyWith(color: theme.textSecondary),
                ),
                const SizedBox(height: LifeOsSpacing.sectionGap),
                if (_loading)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Loading Trash…',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      ),
                    ),
                  )
                else if (_entries.isEmpty)
                  LifeOsCard(
                    child: Column(
                      children: [
                        Icon(
                          LucideIcons.trash2,
                          size: 32,
                          color: theme.textTertiary,
                        ),
                        const SizedBox(height: LifeOsSpacing.md),
                        Text(
                          'Trash is empty',
                          style: LifeOsTypography.cardTitle
                              .copyWith(color: theme.textPrimary),
                        ),
                      ],
                    ),
                  )
                else
                  for (final entry in _entries)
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
                                    entry.title,
                                    style: LifeOsTypography.cardTitle
                                        .copyWith(color: theme.textPrimary),
                                  ),
                                ),
                                Text(
                                  '${entry.daysRemaining}d left',
                                  style: LifeOsTypography.caption.copyWith(
                                    color: theme.amber,
                                    fontFeatures:
                                        LifeOsTypography.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Module: ${entry.module} · Type: ${entry.entityType}',
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textSecondary),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                LifeOsSecondaryButton(
                                  label: 'Restore',
                                  onPressed: () async {
                                    await ref
                                        .read(trashServiceProvider)
                                        .restoreItem(
                                          tableName: entry.tableName,
                                          entityId: entry.entityId,
                                        );
                                    await _load();
                                  },
                                ),
                                const SizedBox(width: 8),
                                LifeOsSecondaryButton(
                                  label: 'Delete Forever',
                                  onPressed: () => _confirmPermanentDelete(entry),
                                ),
                              ],
                            ),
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

  Future<void> _confirmPermanentDelete(TrashEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Permanently?'),
        content: Text(
          '"${entry.title}" will be permanently removed from this device and cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(trashServiceProvider).permanentlyDeleteItem(
            tableName: entry.tableName,
            entityId: entry.entityId,
          );
      await _load();
    }
  }
}
