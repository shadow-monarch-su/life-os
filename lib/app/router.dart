import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/providers/core_providers.dart';
import '../core/services/settings/settings_service.dart';
import '../features/activity/presentation/activity_history_screen.dart';
import '../features/analytics/presentation/analytics_screen.dart';
import '../features/automations/presentation/automations_screen.dart';
import '../features/backup/presentation/backup_sync_screen.dart';
import '../features/creator/presentation/content_studio_screen.dart';
import '../features/custom_sections/presentation/custom_sections_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/foundation/presentation/modules_hub_screen.dart';
import '../features/goals/presentation/goals_screen.dart';
import '../features/habits/presentation/habits_screen.dart';
import '../features/notes/presentation/notes_screen.dart';
import '../features/notes/presentation/quick_note_sheet.dart';
import '../features/notifications/presentation/notification_center_screen.dart';
import '../features/prompts/presentation/prompt_library_screen.dart';
import '../features/search/presentation/global_search_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/tags/presentation/tags_manager_screen.dart';
import '../features/tasks/presentation/tasks_screen.dart';
import '../features/templates/presentation/templates_screen.dart';
import '../features/trash/presentation/trash_screen.dart';
import '../features/voice/presentation/voice_screen.dart';
import '../features/watchlist/presentation/watchlist_screen.dart';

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
              child: DashboardScreen(),
            ),
          ),
          GoRoute(
            path: '/tasks',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: TasksScreen(),
            ),
          ),
          GoRoute(
            path: '/goals',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: GoalsScreen(),
            ),
          ),
          GoRoute(
            path: '/habits',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: HabitsScreen(),
            ),
          ),
          GoRoute(
            path: '/notes',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: NotesScreen(),
            ),
          ),
          GoRoute(
            path: '/studio',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ContentStudioScreen(),
            ),
          ),
          GoRoute(
            path: '/prompts',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: PromptLibraryScreen(),
            ),
          ),
          GoRoute(
            path: '/watchlist',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: WatchlistScreen(),
            ),
          ),
          GoRoute(
            path: '/voice',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: VoiceScreen(),
            ),
          ),
          GoRoute(
            path: '/custom-sections',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: CustomSectionsScreen(),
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
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/templates',
        builder: (context, state) => const TemplatesScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/automations',
        builder: (context, state) => const AutomationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/analytics',
        builder: (context, state) => const AnalyticsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/backup-sync',
        builder: (context, state) => const BackupSyncScreen(),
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

    // Desktop keyboard shortcuts (Ctrl+K Search, Ctrl+N Quick Note, Ctrl+, Settings)
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            context.push('/search'),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
            showQuickNoteSheet(context),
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
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.all(16),
        child: LiquidGlassSurface(
          variant: LiquidGlassVariant.overlay,
          borderRadius: LifeOsRadii.mainCardRadius,
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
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
                LifeOsPrimaryButton(
                  label: 'Quick Note (Route Anywhere)',
                  icon: LucideIcons.zap,
                  expanded: true,
                  onPressed: () {
                    Navigator.of(sheetCtx).pop();
                    showQuickNoteSheet(context);
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    LifeOsFilterChip(
                      label: 'Today & Tasks',
                      leadingIcon: LucideIcons.squareCheck,
                      selected: location == '/tasks',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go('/tasks');
                      },
                    ),
                    LifeOsFilterChip(
                      label: 'Goals',
                      leadingIcon: LucideIcons.target,
                      selected: location == '/goals',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go('/goals');
                      },
                    ),
                    LifeOsFilterChip(
                      label: 'Habits',
                      leadingIcon: LucideIcons.activity,
                      selected: location == '/habits',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go('/habits');
                      },
                    ),
                    LifeOsFilterChip(
                      label: 'Central Notes',
                      leadingIcon: LucideIcons.fileText,
                      selected: location == '/notes',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go('/notes');
                      },
                    ),
                    LifeOsFilterChip(
                      label: 'Content Studio',
                      leadingIcon: LucideIcons.clapperboard,
                      selected: location == '/studio',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go('/studio');
                      },
                    ),
                    LifeOsFilterChip(
                      label: 'Prompt Library',
                      leadingIcon: LucideIcons.sparkles,
                      selected: location == '/prompts',
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        context.go('/prompts');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 8),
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
      ),
    );
  }
}
