import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';

/// Honest Phase-gated staging view for upcoming Phase 5–7 modules whose SQLite
/// schema is finalized in v1 but whose domain workflows are intentionally not
/// started until Phase 4 core foundation is signed off.
class ModuleStagingScreen extends StatelessWidget {
  const ModuleStagingScreen({
    super.key,
    required this.title,
    required this.phaseLabel,
    required this.summary,
    required this.icon,
  });

  final String title;
  final String phaseLabel;
  final String summary;
  final IconData icon;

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
                title,
                style: LifeOsTypography.largeTitle
                    .copyWith(color: theme.textPrimary),
              ),
              const SizedBox(height: LifeOsSpacing.sectionGap),
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: theme.accentSoft,
                            borderRadius: LifeOsRadii.smallControlRadius,
                          ),
                          child: Icon(icon, color: theme.accent),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Scheduled for $phaseLabel',
                                style: LifeOsTypography.cardTitle
                                    .copyWith(color: theme.textPrimary),
                              ),
                              Text(
                                'Local SQLite v1 schema & sync tables are already finalized.',
                                style: LifeOsTypography.caption
                                    .copyWith(color: theme.emerald),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    Text(
                      summary,
                      style: LifeOsTypography.body
                          .copyWith(color: theme.textSecondary),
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

/// Mobile & tablet Modules directory linking live Phase 4 core services and
/// planned Phase 5–7 modules cleanly.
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
                'ACTIVE CORE SERVICES (PHASE 4)',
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
                      icon: LucideIcons.activity,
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
                      icon: LucideIcons.settings,
                      title: 'Settings & Storage Health',
                      subtitle: 'Themes, Quiet Hours, local safety backup',
                      onTap: () => context.go('/settings'),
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
