import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' show Tooltip;

import '../theme/life_os_theme.dart';
import '../tokens/life_os_motion.dart';
import '../tokens/life_os_spacing.dart';
import '../tokens/life_os_typography.dart';
import 'life_os_buttons.dart';
import 'life_os_logo.dart';
import 'liquid_glass_surface.dart';

/// Shared navigation destination descriptor used by both mobile bottom capsule
/// and Windows/desktop sidebar rail.
@immutable
class LifeOsNavDestination {
  const LifeOsNavDestination({
    required this.id,
    required this.label,
    required this.icon,
    this.sectionGroup,
    this.badgeCount = 0,
  });

  final String id;
  final String label;
  final IconData icon;
  final String? sectionGroup;
  final int badgeCount;
}

/// Floating Liquid Glass mobile bottom navigation capsule (68 dp + safe area,
/// 32 dp radius) with 4 symmetrical destinations flanking the elevated 56 dp
/// blue `+` Quick Action button.
class LifeOsFloatingBottomBar extends StatelessWidget {
  const LifeOsFloatingBottomBar({
    super.key,
    required this.destinations,
    required this.selectedId,
    required this.onSelect,
    required this.onQuickAction,
  }) : assert(
          destinations.length == 4,
          'Floating bottom capsule expects exactly 4 tab destinations around the center + button.',
        );

  final List<LifeOsNavDestination> destinations;
  final String selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onQuickAction;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        LifeOsSpacing.screenMargin,
        0,
        LifeOsSpacing.screenMargin,
        bottomInset + 12,
      ),
      child: SizedBox(
        height: LifeOsSpacing.bottomNavHeight,
        child: LiquidGlassSurface(
          variant: LiquidGlassVariant.navigation,
          borderRadius: LifeOsRadii.navigationRadius,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _BottomTabItem(
                destination: destinations[0],
                selected: destinations[0].id == selectedId,
                onTap: () => onSelect(destinations[0].id),
              ),
              _BottomTabItem(
                destination: destinations[1],
                selected: destinations[1].id == selectedId,
                onTap: () => onSelect(destinations[1].id),
              ),
              LifeOsFloatingAddButton(
                onPressed: onQuickAction,
                tooltip: 'Quick Note & Actions',
              ),
              _BottomTabItem(
                destination: destinations[2],
                selected: destinations[2].id == selectedId,
                onTap: () => onSelect(destinations[2].id),
              ),
              _BottomTabItem(
                destination: destinations[3],
                selected: destinations[3].id == selectedId,
                onTap: () => onSelect(destinations[3].id),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomTabItem extends StatelessWidget {
  const _BottomTabItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final LifeOsNavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.pressFeedback,
    );

    return Tooltip(
      message: destination.label,
      child: LifeOsPressable(
        onTap: onTap,
        semanticLabel: destination.label,
        child: AnimatedContainer(
          duration: duration,
          curve: LifeOsMotion.effectiveCurve(
            context,
            LifeOsMotion.standardCurve,
          ),
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: selected ? theme.accentSoft : const Color(0x00000000),
          ),
          child: Center(
            child: Icon(
              destination.icon,
              size: LifeOsSpacing.iconSize,
              color: selected ? theme.accent : theme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Windows / Tablet adaptive collapsible floating Liquid Glass navigation rail.
///
/// Designed natively for mouse, keyboard, and wide displays rather than
/// stretching a mobile bottom bar across a desktop monitor (Section 11).
class LifeOsDesktopNavRail extends StatelessWidget {
  const LifeOsDesktopNavRail({
    super.key,
    required this.destinations,
    required this.selectedId,
    required this.onSelect,
    required this.onQuickAction,
    required this.onSearch,
    required this.collapsed,
    required this.onToggleCollapse,
    this.footer,
  });

  final List<LifeOsNavDestination> destinations;
  final String selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onQuickAction;
  final VoidCallback onSearch;
  final bool collapsed;
  final VoidCallback onToggleCollapse;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.screenTransition,
    );
    final railWidth = collapsed
        ? LifeOsSpacing.desktopRailCollapsed
        : LifeOsSpacing.desktopRailExpanded;

    return AnimatedContainer(
      duration: duration,
      curve: LifeOsMotion.effectiveCurve(context, LifeOsMotion.standardCurve),
      width: railWidth,
      margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = collapsed || constraints.maxWidth < 190;
          String? groupTracker;
          return LiquidGlassSurface(
            variant: LiquidGlassVariant.navigation,
            borderRadius: const BorderRadius.all(Radius.circular(26)),
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 12 : 14,
              vertical: 16,
            ),
            child: Column(
              crossAxisAlignment: isCompact
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.stretch,
              children: [
                // Header row: Life OS logo + collapse button
                Row(
                  mainAxisAlignment: isCompact
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    if (!isCompact)
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const LifeOsLogoMark(size: 34),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'Life OS',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: LifeOsTypography.cardTitle.copyWith(
                                  fontSize: 18,
                                  color: theme.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    LifeOsGlassIconButton(
                      icon: collapsed
                          ? LucideIcons.panelLeftOpen
                          : LucideIcons.panelLeftClose,
                      tooltip:
                          collapsed ? 'Expand sidebar' : 'Collapse sidebar',
                      onPressed: onToggleCollapse,
                      iconSize: 18,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Quick Search trigger pill (Ctrl+K)
                if (isCompact)
                  LifeOsGlassIconButton(
                    icon: LucideIcons.search,
                    tooltip: 'Global Search (Ctrl+K)',
                    onPressed: onSearch,
                    iconSize: 18,
                  )
                else
                  LifeOsPressable(
                    onTap: onSearch,
                    semanticLabel: 'Global Search',
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: theme.isDark
                            ? theme.elevatedSurface.withValues(alpha: 0.72)
                            : theme.secondarySurface.withValues(alpha: 0.65),
                        borderRadius: LifeOsRadii.smallControlRadius,
                        border: Border.all(color: theme.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.search,
                            size: 16,
                            color: theme.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Search…',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTypography.secondary.copyWith(
                                color: theme.textSecondary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.surface,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: theme.cardBorder),
                            ),
                            child: Text(
                              'Ctrl K',
                              style: LifeOsTypography.caption.copyWith(
                                fontSize: 11,
                                color: theme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),

                // Quick Action primary button
                if (isCompact)
                  LifeOsFloatingAddButton(
                    size: 46,
                    onPressed: onQuickAction,
                    tooltip: 'Quick Note & Actions (Ctrl+N)',
                  )
                else
                  LifeOsPrimaryButton(
                    label: 'Quick Capture',
                    icon: LucideIcons.plus,
                    expanded: true,
                    onPressed: onQuickAction,
                  ),

                const SizedBox(height: 16),

                // Scrollable navigation sections
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final item in destinations) ...[
                        if (!isCompact &&
                            item.sectionGroup != null &&
                            item.sectionGroup != groupTracker) ...[
                          Builder(
                            builder: (context) {
                              groupTracker = item.sectionGroup;
                              return Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 12, 10, 6),
                                child: Text(
                                  item.sectionGroup!.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: LifeOsTypography.caption.copyWith(
                                    fontSize: 11,
                                    letterSpacing: 0.6,
                                    color: theme.textTertiary,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                        _RailItem(
                          destination: item,
                          selected: item.id == selectedId,
                          collapsed: isCompact,
                          onTap: () => onSelect(item.id),
                        ),
                      ],
                    ],
                  ),
                ),

                if (footer != null) ...[
                  const SizedBox(height: 8),
                  footer!,
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.collapsed,
    required this.onTap,
  });

  final LifeOsNavDestination destination;
  final bool selected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.pressFeedback,
    );

    final child = AnimatedContainer(
      duration: duration,
      height: 44,
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
      decoration: BoxDecoration(
        borderRadius: LifeOsRadii.smallControlRadius,
        color: selected ? theme.accentSoft : const Color(0x00000000),
      ),
      child: Row(
        mainAxisAlignment:
            collapsed ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Icon(
            destination.icon,
            size: 20,
            color: selected ? theme.accent : theme.textSecondary,
          ),
          if (!collapsed) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LifeOsTypography.secondary.copyWith(
                  fontSize: 14.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected ? theme.accent : theme.textPrimary,
                ),
              ),
            ),
            if (destination.badgeCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? theme.accent : theme.secondarySurface,
                  borderRadius: LifeOsRadii.pillRadius,
                ),
                child: Text(
                  '${destination.badgeCount}',
                  style: LifeOsTypography.caption.copyWith(
                    fontSize: 11,
                    color: selected
                        ? const Color(0xFFFFFFFF)
                        : theme.textSecondary,
                    fontFeatures: LifeOsTypography.tabularFigures,
                  ),
                ),
              ),
          ],
        ],
      ),
    );

    return Tooltip(
      message: collapsed ? destination.label : '',
      child: LifeOsPressable(
        onTap: onTap,
        semanticLabel: destination.label,
        child: child,
      ),
    );
  }
}
