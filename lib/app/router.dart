import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/providers/core_providers.dart';
import '../core/services/settings/settings_service.dart';
import '../features/activity/presentation/activity_history_screen.dart';
import '../features/foundation/presentation/foundation_home_screen.dart';
import '../features/foundation/presentation/modules_hub_screen.dart';
import '../features/notifications/presentation/notification_center_screen.dart';
import '../features/search/presentation/global_search_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/tags/presentation/tags_manager_screen.dart';
import '../features/trash/presentation/trash_screen.dart';

/// Typed GoRouter 18 configuration uniting the adaptive Android Floating Glass
/// Bottom Bar and Windows Collapsible Glass Sidebar with full deep-link routes.
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/',
    routes: [
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) => _LifeOsAdaptiveShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: FoundationHomeScreen(),
            ),
          ),
          GoRoute(
            path: '/tasks',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Today & Tasks',
                phaseLabel: 'Phase 5 (Core Productivity)',
                icon: LucideIcons.squareCheck,
                summary:
                    'Recurring task templates, on-demand Today generation, non-carryover missed recurring tracking, automatic manual carryover with postponement history, required subtasks, and separate analytics.',
              ),
            ),
          ),
          GoRoute(
            path: '/goals',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Goals',
                phaseLabel: 'Phase 5 (Core Productivity)',
                icon: LucideIcons.target,
                summary:
                    'Dedicated goal tracking supporting task-based, milestone-based, numeric measurable, and manual progress methods.',
              ),
            ),
          ),
          GoRoute(
            path: '/habits',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Habits',
                phaseLabel: 'Phase 5 (Core Productivity)',
                icon: LucideIcons.activity,
                summary:
                    'Daily/weekly/monthly/yearly habit analytics, streaks, non-breaking rest days, and duplicate-free updates from linked recurring tasks.',
              ),
            ),
          ),
          GoRoute(
            path: '/notes',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Notes',
                phaseLabel: 'Phase 5 (Core Productivity)',
                icon: LucideIcons.fileText,
                summary:
                    'Global Quick Note capture with destination routing into Scripts, Titles, Prompts, General Notes, and Custom Sections.',
              ),
            ),
          ),
          GoRoute(
            path: '/studio',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Content Studio',
                phaseLabel: 'Phase 6 (Creator Modules)',
                icon: LucideIcons.clapperboard,
                summary:
                    'Dynamic multi-channel management, Titles gallery/list, Scripts, active Content Library, and configurable production pipeline.',
              ),
            ),
          ),
          GoRoute(
            path: '/prompts',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Prompt Library',
                phaseLabel: 'Phase 6 (Creator Modules)',
                icon: LucideIcons.sparkles,
                summary:
                    'Structured AI prompt & skill library with target platforms (ChatGPT, Gemini, Claude, Universal), attachments, version history, and archive.',
              ),
            ),
          ),
          GoRoute(
            path: '/watchlist',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Watchlist',
                phaseLabel: 'Phase 7 (Advanced Modules)',
                icon: LucideIcons.tv,
                summary:
                    'Anime, movies, web series, K-dramas, websites, and custom categories with episode/season progress and archive.',
              ),
            ),
          ),
          GoRoute(
            path: '/voice',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Deep Voice Practice',
                phaseLabel: 'Phase 7 (Advanced Modules)',
                icon: LucideIcons.mic,
                summary:
                    'Daily recurring vocal drills, period progress bars, local recordings, and separate measurable improvement tracking.',
              ),
            ),
          ),
          GoRoute(
            path: '/custom-sections',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModuleStagingScreen(
                title: 'Custom Sections',
                phaseLabel: 'Phase 7 (Advanced Modules)',
                icon: LucideIcons.layers,
                summary:
                    'No-code custom database builder supporting 11 field types and List, Gallery, Table, Calendar, and Board views — backed by v1 schema tables already live today.',
              ),
            ),
          ),
          GoRoute(
            path: '/modules',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ModulesHubScreen(),
            ),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: SettingsScreen(),
            ),
          ),
        ],
      ),
      // Full-screen / pushable shared core service routes
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/search',
        builder: (context, state) => const GlobalSearchScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/notifications',
        builder: (context, state) => const NotificationCenterScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/tags',
        builder: (context, state) => const TagsManagerScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/activity',
        builder: (context, state) => const ActivityHistoryScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/trash',
        builder: (context, state) => const TrashScreen(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _LifeOsAdaptiveShell extends ConsumerWidget {
  const _LifeOsAdaptiveShell({
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  static const List<LifeOsNavDestination> _mobileDestinations = [
    LifeOsNavDestination(id: '/', label: 'Dashboard', icon: LucideIcons.home),
    LifeOsNavDestination(
      id: '/tasks',
      label: 'Tasks',
      icon: LucideIcons.squareCheck,
    ),
    LifeOsNavDestination(
      id: '/studio',
      label: 'Studio',
      icon: LucideIcons.clapperboard,
    ),
    LifeOsNavDestination(
      id: '/modules',
      label: 'Modules',
      icon: LucideIcons.layoutGrid,
    ),
  ];

  static const List<LifeOsNavDestination> _desktopDestinations = [
    LifeOsNavDestination(
      id: '/',
      label: 'Dashboard',
      icon: LucideIcons.home,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: '/tasks',
      label: 'Today & Tasks',
      icon: LucideIcons.squareCheck,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: '/goals',
      label: 'Goals',
      icon: LucideIcons.target,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: '/habits',
      label: 'Habits',
      icon: LucideIcons.activity,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: '/notes',
      label: 'Notes',
      icon: LucideIcons.fileText,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: '/studio',
      label: 'Content Studio',
      icon: LucideIcons.clapperboard,
      sectionGroup: 'Creator',
    ),
    LifeOsNavDestination(
      id: '/prompts',
      label: 'Prompt Library',
      icon: LucideIcons.sparkles,
      sectionGroup: 'Creator',
    ),
    LifeOsNavDestination(
      id: '/watchlist',
      label: 'Watchlist',
      icon: LucideIcons.tv,
      sectionGroup: 'Personal',
    ),
    LifeOsNavDestination(
      id: '/voice',
      label: 'Deep Voice',
      icon: LucideIcons.mic,
      sectionGroup: 'Personal',
    ),
    LifeOsNavDestination(
      id: '/custom-sections',
      label: 'Custom Sections',
      icon: LucideIcons.layers,
      sectionGroup: 'Builder',
    ),
    LifeOsNavDestination(
      id: '/settings',
      label: 'Settings',
      icon: LucideIcons.settings,
      sectionGroup: 'System',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.lifeOs;
    final settings =
        ref.watch(settingsStreamProvider).asData?.value ?? const LifeOsSettings();
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);

    final Widget scaffold = layout.usesSidebarNavigation
        ? Scaffold(
            backgroundColor: theme.background,
            body: Row(
              children: [
                LifeOsDesktopNavRail(
                  destinations: _desktopDestinations,
                  selectedId: location,
                  collapsed: settings.sidebarCollapsed,
                  onToggleCollapse: () => ref
                      .read(settingsServiceProvider)
                      .setSidebarCollapsed(!settings.sidebarCollapsed),
                  onSelect: (route) => context.go(route),
                  onQuickAction: () => _openQuickCaptureSheet(context),
                  onSearch: () => context.push('/search'),
                ),
                Expanded(child: child),
              ],
            ),
          )
        : Scaffold(
            backgroundColor: theme.background,
            extendBody: true,
            body: child,
            bottomNavigationBar: LifeOsFloatingBottomBar(
              destinations: _mobileDestinations,
              selectedId: _mobileDestinations.any((d) => d.id == location)
                  ? location
                  : '/modules',
              onSelect: (route) => context.go(route),
              onQuickAction: () => _openQuickCaptureSheet(context),
            ),
          );

    // Desktop keyboard shortcuts (Ctrl+K Global Search, Ctrl+, Settings)
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            context.push('/search'),
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            context.go('/settings'),
      },
      child: Focus(autofocus: true, child: scaffold),
    );
  }

  void _openQuickCaptureSheet(BuildContext context) {
    final theme = context.lifeOs;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(16),
        child: LiquidGlassSurface(
          variant: LiquidGlassVariant.overlay,
          borderRadius: LifeOsRadii.mainCardRadius,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Quick Actions',
                style: LifeOsTypography.sectionTitle
                    .copyWith(color: theme.textPrimary),
              ),
              const SizedBox(height: 12),
              LifeOsSecondaryButton(
                label: 'Global Search (FTS5)',
                icon: LucideIcons.search,
                expanded: true,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/search');
                },
              ),
              const SizedBox(height: 8),
              LifeOsSecondaryButton(
                label: 'Offline Notifications & Reminders',
                icon: LucideIcons.bell,
                expanded: true,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/notifications');
                },
              ),
              const SizedBox(height: 8),
              LifeOsSecondaryButton(
                label: 'Tags Manager',
                icon: LucideIcons.tag,
                expanded: true,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/tags');
                },
              ),
              const SizedBox(height: 8),
              LifeOsSecondaryButton(
                label: 'Trash (6-Month Retention)',
                icon: LucideIcons.trash2,
                expanded: true,
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/trash');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
