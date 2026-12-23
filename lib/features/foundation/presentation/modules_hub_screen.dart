import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';

/// Mobile & tablet Modules directory linking every live Life OS module and
/// offline core service cleanly.
class ModulesHubScreen extends StatelessWidget {
  const ModulesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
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
              Text(
                'Modules & Services',
                style: LifeOsTypography.largeTitle
                    .copyWith(color: theme.textPrimary),
              ),
              const SizedBox(height: LifeOsSpacing.sectionGap),
              Text(
                'CORE PRODUCTIVITY (LIVE)',
                style: LifeOsTypography.caption.copyWith(
                  color: theme.textTertiary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              LifeOsCard(
                child: Column(
                  children: [
                    _HubRow(
                      icon: LucideIcons.home,
                      title: 'Command Center Dashboard',
                      subtitle: 'Customizable overview, Today, focus timer',
                      onTap: () => context.go('/'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.squareCheck,
                      title: 'Today & Tasks',
                      subtitle: 'Recurring templates, manual tasks, period stats',
                      onTap: () => context.go('/tasks'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.target,
                      title: 'Goals',
                      subtitle: 'Task, milestone, numeric, and manual progress',
                      onTap: () => context.go('/goals'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.activity,
                      title: 'Habits',
                      subtitle: 'Streaks, rest days, linked recurring task sync',
                      onTap: () => context.go('/habits'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.fileText,
                      title: 'Notes & Quick Capture',
                      subtitle: 'Central filterable notes with routed destinations',
                      onTap: () => context.go('/notes'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sectionGap),
              Text(
                'CORE SERVICES (LIVE)',
                style: LifeOsTypography.caption.copyWith(
                  color: theme.textTertiary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              LifeOsCard(
                child: Column(
                  children: [
                    _HubRow(
                      icon: LucideIcons.search,
                      title: 'Global Search (FTS5)',
                      subtitle: 'Offline search across built-in & custom fields',
                      onTap: () => context.push('/search'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.bell,
                      title: 'Notification Center',
                      subtitle: 'Offline reminders, quiet hours, snooze',
                      onTap: () => context.push('/notifications'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.tag,
                      title: 'Tags Manager',
                      subtitle: 'Global & scoped tags, rename, atomic merge',
                      onTap: () => context.push('/tags'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.history,
                      title: 'Activity History',
                      subtitle: 'Significant mutations & safety backup audit',
                      onTap: () => context.push('/activity'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.trash2,
                      title: 'Trash (6-Month Retention)',
                      subtitle: 'Restore or permanently purge deleted items',
                      onTap: () => context.push('/trash'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.shieldCheck,
                      title: 'Backup, Sync & Security',
                      subtitle: 'AES-256-GCM backups, Drive sync & App Lock',
                      onTap: () => context.push('/backup-sync'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.settings,
                      title: 'Settings & Storage Health',
                      subtitle: 'Themes, Quiet Hours, local safety backup',
                      onTap: () => context.go('/settings'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sectionGap),
              Text(
                'CREATOR STUDIO (LIVE)',
                style: LifeOsTypography.caption.copyWith(
                  color: theme.textTertiary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              LifeOsCard(
                child: Column(
                  children: [
                    _HubRow(
                      icon: LucideIcons.clapperboard,
                      title: 'Content Studio',
                      subtitle: 'Dynamic channels, Titles, Scripts, Library & Pipeline',
                      onTap: () => context.go('/studio'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.sparkles,
                      title: 'Prompt Library',
                      subtitle: 'AI prompts, skills, attachments & version history',
                      onTap: () => context.go('/prompts'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sectionGap),
              Text(
                'PERSONAL & BUILDER (LIVE)',
                style: LifeOsTypography.caption.copyWith(
                  color: theme.textTertiary,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sm),
              LifeOsCard(
                child: Column(
                  children: [
                    _HubRow(
                      icon: LucideIcons.tv,
                      title: 'Watchlist',
                      subtitle: 'Anime, movies, series, custom categories & archive',
                      onTap: () => context.go('/watchlist'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.mic,
                      title: 'Deep Voice Practice',
                      subtitle: 'Daily drills, period bars & separate vocal metrics',
                      onTap: () => context.go('/voice'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.layers,
                      title: 'Custom Sections',
                      subtitle: 'No-code database builder (11 fields, 5 views)',
                      onTap: () => context.go('/custom-sections'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.layoutTemplate,
                      title: 'Template Library',
                      subtitle: 'Reusable cross-module blueprints (copy on apply)',
                      onTap: () => context.push('/templates'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.workflow,
                      title: 'Offline Automations',
                      subtitle: 'Trigger → Conditions → Actions with loop guard',
                      onTap: () => context.push('/automations'),
                    ),
                    const Divider(),
                    _HubRow(
                      icon: LucideIcons.chartColumnIncreasing,
                      title: 'Unified Analytics & Links',
                      subtitle: 'Cross-module metrics & universal relationships',
                      onTap: () => context.push('/analytics'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HubRow extends StatelessWidget {
  const _HubRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return LifeOsPressable(
      onTap: onTap,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: LifeOsTypography.bodyMedium
                        .copyWith(color: theme.textPrimary),
                  ),
                  Text(
                    subtitle,
                    style: LifeOsTypography.secondary
                        .copyWith(color: theme.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: theme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
