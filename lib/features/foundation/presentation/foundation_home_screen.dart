import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/settings/settings_service.dart';

/// Phase 4 Command Center home screen preserving the locked Phase 3 Light/Dark
/// Liquid Glass visual identity while surfacing strictly real local SQLite
/// diagnostics and Phase 4 core services (zero placeholder tasks or fake data).
class FoundationHomeScreen extends ConsumerWidget {
  const FoundationHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final settings =
        ref.watch(settingsStreamProvider).asData?.value ?? const LifeOsSettings();
    final unreadCount =
        ref.watch(unreadNotificationCountProvider).asData?.value ?? 0;
    final pendingSync =
        ref.watch(pendingSyncCountProvider).asData?.value ?? 0;
    final healthAsync = ref.watch(databaseHealthProvider);

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;
    final now = DateTime.now();
    final greeting = _greetingForHour(now.hour);
    final formattedDate = DateFormat('EEE, MMM d').format(now);

    return Stack(
      children: [
        const AtmosphericMountainBackdrop(height: 300),
        SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: LifeOsSpacing.desktopMaxContentWidth,
              ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  LifeOsSpacing.screenMargin,
                  topPadding > 0 ? 8 : 16,
                  LifeOsSpacing.screenMargin,
                  bottomReserve,
                ),
                children: [
                  // Top Bar (matches locked Phase 3 Liquid Glass design)
                  Row(
                    children: [
                      if (!layout.usesSidebarNavigation) ...[
                        const LifeOsLogoMark(size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Life OS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTypography.sectionTitle.copyWith(
                              fontSize: 20,
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                      ] else
                        Expanded(
                          child: Text(
                            'Command Center',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTypography.sectionTitle.copyWith(
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: LucideIcons.search,
                        tooltip: 'Global Search (Ctrl+K)',
                        onPressed: () => context.push('/search'),
                      ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          LifeOsGlassIconButton(
                            icon: LucideIcons.bell,
                            tooltip: 'Notifications',
                            onPressed: () => context.push('/notifications'),
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              right: 2,
                              top: 2,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: theme.accent,
                                  border: Border.all(
                                    color: theme.surface,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: theme.isDark
                            ? LucideIcons.sunMedium
                            : LucideIcons.moon,
                        tooltip: 'Toggle Light / Dark',
                        onPressed: () => ref
                            .read(settingsServiceProvider)
                            .setThemeMode(
                              theme.isDark ? ThemeMode.light : ThemeMode.dark,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // Atmospheric Hero Greeting
                  Text(
                    greeting,
                    style: LifeOsTypography.cardTitle.copyWith(
                      fontWeight: FontWeight.w400,
                      color: theme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    settings.effectiveGreetingName,
                    style: LifeOsTypography.largeTitle.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formattedDate,
                    style: LifeOsTypography.secondary.copyWith(
                      color: theme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // 4 Frosted Shortcut Tiles matching locked Phase 3 visual
                  Row(
                    children: [
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.squareCheck,
                          iconColor: theme.accent,
                          label: 'Tasks',
                          onTap: () => context.go('/tasks'),
                        ),
                      ),
                      const SizedBox(width: LifeOsSpacing.md),
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.target,
                          label: 'Goals',
                          onTap: () => context.go('/goals'),
                        ),
                      ),
                      const SizedBox(width: LifeOsSpacing.md),
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.activity,
                          iconColor: theme.cyan,
                          label: 'Habits',
                          onTap: () => context.go('/habits'),
                        ),
                      ),
                      const SizedBox(width: LifeOsSpacing.md),
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.clapperboard,
                          label: 'Studio',
                          onTap: () => context.go('/studio'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // Live Offline Foundation Status Card (Real SQLite Data)
                  LifeOsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Core Foundation Online (Offline-First)',
                                    style: LifeOsTypography.cardTitle
                                        .copyWith(color: theme.textPrimary),
                                  ),
                                  const SizedBox(height: 4),
                                  healthAsync.when(
                                    data: (h) => Text(
                                      'SQLite v${h.schemaVersion} · ${h.journalMode.toUpperCase()} · '
                                      'Integrity ${h.integrityOk ? 'OK' : 'Check'} · '
                                      '$pendingSync pending sync entries',
                                      style: LifeOsTypography.secondary
                                          .copyWith(color: theme.textSecondary),
                                    ),
                                    loading: () => Text(
                                      'Verifying local SQLite engine…',
                                      style: LifeOsTypography.secondary
                                          .copyWith(color: theme.textSecondary),
                                    ),
                                    error: (e, _) => Text(
                                      'DB error: $e',
                                      style: LifeOsTypography.secondary
                                          .copyWith(color: theme.red),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: LifeOsSpacing.md),
                            Icon(
                              LucideIcons.shieldCheck,
                              size: 28,
                              color: theme.emerald,
                            ),
                          ],
                        ),
                        const SizedBox(height: LifeOsSpacing.cardPadding),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            LifeOsSecondaryButton(
                              label: 'Search (FTS5)',
                              icon: LucideIcons.search,
                              onPressed: () => context.push('/search'),
                            ),
                            LifeOsSecondaryButton(
                              label: 'Tags',
                              icon: LucideIcons.tag,
                              onPressed: () => context.push('/tags'),
                            ),
                            LifeOsSecondaryButton(
                              label: 'Notifications ($unreadCount)',
                              icon: LucideIcons.bell,
                              onPressed: () => context.push('/notifications'),
                            ),
                            LifeOsSecondaryButton(
                              label: 'Trash',
                              icon: LucideIcons.trash2,
                              onPressed: () => context.push('/trash'),
                            ),
                            LifeOsSecondaryButton(
                              label: 'Settings',
                              icon: LucideIcons.settings,
                              onPressed: () => context.go('/settings'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _greetingForHour(int hour) {
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }
}
