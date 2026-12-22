import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import 'theme_controller.dart';

/// Root Life OS application widget using Riverpod 3.5 and standalone
/// `material_ui` with matched Light & Dark Liquid Glass themes.
class LifeOsApp extends ConsumerWidget {
  const LifeOsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    return MaterialApp(
      title: 'Life OS',
      debugShowCheckedModeBanner: false,
      themeMode: appearance.themeMode,
      theme: LifeOsTheme.light(
        reduceTransparency: appearance.reduceTransparency,
      ),
      darkTheme: LifeOsTheme.dark(
        reduceTransparency: appearance.reduceTransparency,
      ),
      home: const _AdaptiveDesignShell(),
    );
  }
}

/// Phase 3 adaptive shell showcasing the Design System and responsive Android
/// mobile vs Windows desktop layout mechanics prior to Phase 4 Drift & GoRouter
/// integration.
class _AdaptiveDesignShell extends ConsumerStatefulWidget {
  const _AdaptiveDesignShell();

  @override
  ConsumerState<_AdaptiveDesignShell> createState() =>
      _AdaptiveDesignShellState();
}

class _AdaptiveDesignShellState extends ConsumerState<_AdaptiveDesignShell> {
  String _selectedRoute = 'dashboard';
  bool _railCollapsed = false;
  String _taskSegment = 'today';

  static const List<LifeOsNavDestination> _mobileDestinations = [
    LifeOsNavDestination(
      id: 'dashboard',
      label: 'Dashboard',
      icon: LucideIcons.home,
    ),
    LifeOsNavDestination(
      id: 'tasks',
      label: 'Tasks',
      icon: LucideIcons.squareCheck,
    ),
    LifeOsNavDestination(
      id: 'studio',
      label: 'Studio',
      icon: LucideIcons.clapperboard,
    ),
    LifeOsNavDestination(
      id: 'modules',
      label: 'Modules',
      icon: LucideIcons.layoutGrid,
    ),
  ];

  static const List<LifeOsNavDestination> _desktopDestinations = [
    LifeOsNavDestination(
      id: 'dashboard',
      label: 'Dashboard',
      icon: LucideIcons.home,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: 'tasks',
      label: 'Today & Tasks',
      icon: LucideIcons.squareCheck,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: 'goals',
      label: 'Goals',
      icon: LucideIcons.target,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: 'habits',
      label: 'Habits',
      icon: LucideIcons.activity,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: 'notes',
      label: 'Notes',
      icon: LucideIcons.fileText,
      sectionGroup: 'Core',
    ),
    LifeOsNavDestination(
      id: 'studio',
      label: 'Content Studio',
      icon: LucideIcons.clapperboard,
      sectionGroup: 'Creator',
    ),
    LifeOsNavDestination(
      id: 'prompts',
      label: 'Prompt Library',
      icon: LucideIcons.sparkles,
      sectionGroup: 'Creator',
    ),
    LifeOsNavDestination(
      id: 'watchlist',
      label: 'Watchlist',
      icon: LucideIcons.tv,
      sectionGroup: 'Personal',
    ),
    LifeOsNavDestination(
      id: 'voice',
      label: 'Deep Voice',
      icon: LucideIcons.mic,
      sectionGroup: 'Personal',
    ),
    LifeOsNavDestination(
      id: 'custom',
      label: 'Custom Sections',
      icon: LucideIcons.layers,
      sectionGroup: 'Builder',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final appearance = ref.watch(appearanceProvider);
    final width = MediaQuery.sizeOf(context).width;
    final layoutClass = LifeOsLayoutClass.fromWidth(width);

    final bodyContent = _buildMainBody(context, theme, appearance, layoutClass);

    if (layoutClass.usesSidebarNavigation) {
      return Scaffold(
        backgroundColor: theme.background,
        body: Row(
          children: [
            LifeOsDesktopNavRail(
              destinations: _desktopDestinations,
              selectedId: _selectedRoute,
              collapsed: _railCollapsed,
              onToggleCollapse: () {
                setState(() => _railCollapsed = !_railCollapsed);
              },
              onSelect: (id) => setState(() => _selectedRoute = id),
              onQuickAction: () => _showPhaseStatusBanner(context, 'Quick Capture'),
              onSearch: () => _showPhaseStatusBanner(context, 'Global Search'),
            ),
            Expanded(child: bodyContent),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.background,
      extendBody: true,
      body: bodyContent,
      bottomNavigationBar: LifeOsFloatingBottomBar(
        destinations: _mobileDestinations,
        selectedId: _mobileDestinations.any((d) => d.id == _selectedRoute)
            ? _selectedRoute
            : 'modules',
        onSelect: (id) => setState(() => _selectedRoute = id),
        onQuickAction: () => _showPhaseStatusBanner(context, 'Quick Capture'),
      ),
    );
  }

  Widget _buildMainBody(
    BuildContext context,
    LifeOsThemeExtension theme,
    AppearanceSettings appearance,
    LifeOsLayoutClass layoutClass,
  ) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final bottomReserve = layoutClass.usesSidebarNavigation ? 32.0 : 120.0;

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
                  // Top Bar
                  Row(
                    children: [
                      if (!layoutClass.usesSidebarNavigation) ...[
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
                            'Design System & Shell',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTypography.sectionTitle.copyWith(
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: theme.isDark
                            ? LucideIcons.sunMedium
                            : LucideIcons.moon,
                        tooltip: 'Toggle Light / Dark theme',
                        onPressed: () {
                          ref.read(appearanceProvider.notifier).setThemeMode(
                                theme.isDark ? ThemeMode.light : ThemeMode.dark,
                              );
                        },
                      ),
                      const SizedBox(width: LifeOsSpacing.sm),
                      LifeOsGlassIconButton(
                        icon: LucideIcons.search,
                        tooltip: 'Global Search',
                        onPressed: () =>
                            _showPhaseStatusBanner(context, 'Global Search'),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // Greeting Hero
                  Text(
                    'Phase 3 Foundation,',
                    style: LifeOsTypography.cardTitle.copyWith(
                      fontWeight: FontWeight.w400,
                      color: theme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Life OS',
                    style: LifeOsTypography.largeTitle.copyWith(
                      color: theme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // 4 Frosted Shortcut Tiles
                  Row(
                    children: [
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.squareCheck,
                          iconColor: theme.accent,
                          label: 'Tasks',
                          onTap: () => setState(() => _selectedRoute = 'tasks'),
                        ),
                      ),
                      const SizedBox(width: LifeOsSpacing.md),
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.target,
                          label: 'Goals',
                          onTap: () => setState(() => _selectedRoute = 'goals'),
                        ),
                      ),
                      const SizedBox(width: LifeOsSpacing.md),
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.activity,
                          iconColor: theme.cyan,
                          label: 'Habits',
                          onTap: () =>
                              setState(() => _selectedRoute = 'habits'),
                        ),
                      ),
                      const SizedBox(width: LifeOsSpacing.md),
                      Expanded(
                        child: LifeOsShortcutTile(
                          icon: LucideIcons.clapperboard,
                          label: 'Studio',
                          onTap: () =>
                              setState(() => _selectedRoute = 'studio'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: LifeOsSpacing.sectionGap),

                  // Controls & Progress Verification Card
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
                                    'Today',
                                    style: LifeOsTypography.sectionTitle
                                        .copyWith(color: theme.textPrimary),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Local SQLite persistence wires in Phase 4–5',
                                    style: LifeOsTypography.secondary.copyWith(
                                      color: theme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: LifeOsSpacing.md),
                            const LifeOsProgressRing(progress: 0.0),
                          ],
                        ),
                        const SizedBox(height: LifeOsSpacing.cardPadding),
                        LifeOsSegmentedControl<String>(
                          selected: _taskSegment,
                          onChanged: (v) => setState(() => _taskSegment = v),
                          segments: const [
                            LifeOsSegment(value: 'today', label: 'Today'),
                            LifeOsSegment(value: 'upcoming', label: 'Upcoming'),
                            LifeOsSegment(value: 'all', label: 'All'),
                          ],
                        ),
                        const SizedBox(height: LifeOsSpacing.cardPadding),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Reduce Transparency (Performance Mode)',
                                style: LifeOsTypography.body.copyWith(
                                  color: theme.textPrimary,
                                ),
                              ),
                            ),
                            LifeOsSwitch(
                              value: appearance.reduceTransparency,
                              semanticLabel: 'Reduce Transparency',
                              onChanged: (_) => ref
                                  .read(appearanceProvider.notifier)
                                  .toggleReduceTransparency(),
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

  void _showPhaseStatusBanner(BuildContext context, String feature) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text('$feature wires in Phase 4 (Core Foundation).'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
