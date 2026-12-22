import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../advanced/advanced_providers.dart';

/// Unified Cross-Module Offline Analytics & Universal Relationships Explorer.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final snapAsync = ref.watch(unifiedAnalyticsSnapshotProvider);
    final db = ref.watch(appDatabaseProvider);

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'Unified Analytics',
          style: LifeOsTypography.sectionTitle.copyWith(color: theme.textPrimary),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: snapAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading analytics: $e')),
            data: (s) => ListView(
              padding: const EdgeInsets.all(LifeOsSpacing.screenMargin),
              children: [
                // Tasks & Focus Overview
                LifeOsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tasks & Deep Work',
                        style: LifeOsTypography.sectionTitle
                            .copyWith(color: theme.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      _StatLine(
                        label: 'Recurring Today / Week / Month / Year',
                        value:
                            '${(s.tasks.todayRecurring.completionRate * 100).round()}% · ${(s.tasks.weeklyRecurring.completionRate * 100).round()}% · ${(s.tasks.monthlyRecurring.completionRate * 100).round()}% · ${(s.tasks.yearlyRecurring.completionRate * 100).round()}%',
                      ),
                      _StatLine(
                        label: 'Manual Completed (Month)',
                        value: '${s.tasks.monthlyManual.completedInPeriod}',
                      ),
                      _StatLine(
                        label: 'Total Focus Time Recorded',
                        value: '${s.totalFocusMinutes} min',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),

                // Goals, Habits & Deep Voice
                LifeOsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Goals, Habits & Deep Voice',
                        style: LifeOsTypography.sectionTitle
                            .copyWith(color: theme.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      _StatLine(
                        label: 'Active Goals (Avg Progress)',
                        value:
                            '${s.activeGoalsCount} (${s.averageGoalProgressPct.round()}%)',
                      ),
                      _StatLine(
                        label: 'Active Habits / 30d Check-ins',
                        value:
                            '${s.activeHabitsCount} habits · ${s.habitLogsLast30Days} check-ins',
                      ),
                      _StatLine(
                        label: 'Deep Voice Drills (Week / Month / Year)',
                        value:
                            '${s.voice.weekly.percent}% · ${s.voice.monthly.percent}% · ${s.voice.yearly.percent}%',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),

                // Creator Studio, Watchlist & Custom Sections
                LifeOsCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Creator Studio, Watchlist & Custom DBs',
                        style: LifeOsTypography.sectionTitle
                            .copyWith(color: theme.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      _StatLine(
                        label: 'Channels / Library Ready / Published',
                        value:
                            '${s.channelsCount} · ${s.readyInContentLibrary} · ${s.publishedVideosCount}',
                      ),
                      _StatLine(
                        label: 'Prompt Library (Active)',
                        value: '${s.promptsCount}',
                      ),
                      _StatLine(
                        label: 'Watchlist (Active / Completed)',
                        value:
                            '${s.watchlistActiveCount} / ${s.watchlistCompletedCount}',
                      ),
                      _StatLine(
                        label: 'Custom Sections / Records',
                        value:
                            '${s.customSectionsCount} sections · ${s.customRecordsCount} records',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),

                // Universal Relationships Ledger Preview
                StreamBuilder<List<EntityLink>>(
                  stream: (db.select(db.entityLinks)
                        ..where((t) => t.deletedAt.isNull()))
                      .watch(),
                  builder: (context, linkSnap) {
                    final links = linkSnap.data ?? const <EntityLink>[];
                    return LifeOsCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                LucideIcons.link2,
                                size: 18,
                                color: theme.accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Universal Relationships (${links.length})',
                                style: LifeOsTypography.sectionTitle
                                    .copyWith(color: theme.textPrimary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (links.isEmpty)
                            Text(
                              'Cross-module links (Notes ↔ Tasks/Goals/Scripts/Custom Records) appear here automatically.',
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textSecondary),
                            )
                          else
                            for (final l in links.take(10))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  '${l.sourceType} → ${l.targetType} (${l.relationLabel}, ${l.cardinality})',
                                  style: LifeOsTypography.secondary
                                      .copyWith(color: theme.textSecondary),
                                ),
                              ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: LifeOsTypography.secondary
                  .copyWith(color: theme.textSecondary),
            ),
          ),
          Text(
            value,
            style: LifeOsTypography.bodyMedium.copyWith(
              color: theme.textPrimary,
              fontFeatures: LifeOsTypography.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
