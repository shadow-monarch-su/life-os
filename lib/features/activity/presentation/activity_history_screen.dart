import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/activity/activity_log_service.dart';

/// Live offline Activity History screen filtered by module.
class ActivityHistoryScreen extends ConsumerStatefulWidget {
  const ActivityHistoryScreen({super.key});

  @override
  ConsumerState<ActivityHistoryScreen> createState() =>
      _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends ConsumerState<ActivityHistoryScreen> {
  String? _moduleFilter;

  static const List<(String?, String)> _modules = [
    (null, 'All'),
    ('tasks', 'Tasks'),
    ('goals', 'Goals'),
    ('tags', 'Tags'),
    ('settings', 'Backups & Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final service = ref.watch(activityLogServiceProvider);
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
            child: StreamBuilder<List<ActivityLog>>(
              stream: service.watchLogs(ActivityFilter(module: _moduleFilter)),
              builder: (context, snapshot) {
                final logs = snapshot.data ?? const <ActivityLog>[];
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
                            'Activity History',
                            style: LifeOsTypography.largeTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (modKey, label) in _modules) ...[
                            LifeOsFilterChip(
                              label: label,
                              selected: _moduleFilter == modKey,
                              onTap: () =>
                                  setState(() => _moduleFilter = modKey),
                            ),
                            const SizedBox(width: LifeOsSpacing.sm),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.sectionGap),
                    if (logs.isEmpty)
                      LifeOsCard(
                        child: Text(
                          'No significant events recorded yet. Creating tags, running backups, completing tasks, or restoring items will appear here.',
                          style: LifeOsTypography.secondary
                              .copyWith(color: theme.textSecondary),
                        ),
                      )
                    else
                      for (final log in logs)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: LifeOsSpacing.sm),
                          child: LifeOsCard(
                            isSecondary: true,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  LucideIcons.activity,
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
                                        log.summary,
                                        style: LifeOsTypography.bodyMedium
                                            .copyWith(color: theme.textPrimary),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${log.module} · ${log.action} · ${log.occurredAt.substring(0, 19).replaceFirst('T', ' ')} UTC',
                                        style: LifeOsTypography.caption
                                            .copyWith(
                                          color: theme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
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
}
