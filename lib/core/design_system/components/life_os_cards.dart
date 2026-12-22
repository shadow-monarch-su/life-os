import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/life_os_theme.dart';
import '../tokens/life_os_spacing.dart';
import '../tokens/life_os_typography.dart';
import 'life_os_buttons.dart';
import 'liquid_glass_surface.dart';

/// Quieter adaptive surface card for content modules (Section 10H).
///
/// Uses clean solid/subtle-elevated materials (22 dp main radius or 16 dp
/// secondary radius) with refined hairline border and soft shadow rather than
/// stacked blur layers, maintaining crisp readability and 60/120fps scrolling.
class LifeOsCard extends StatelessWidget {
  const LifeOsCard({
    super.key,
    required this.child,
    this.padding = LifeOsSpacing.cardInsets,
    this.margin,
    this.isSecondary = false,
    this.elevated = false,
    this.onTap,
    this.semanticLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final bool isSecondary;
  final bool elevated;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final radius = isSecondary
        ? LifeOsRadii.secondaryCardRadius
        : LifeOsRadii.mainCardRadius;

    final Color surfaceColor = elevated
        ? theme.elevatedSurface
        : theme.surface;

    final card = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: radius,
        border: Border.all(
          color: theme.cardBorder,
          width: LifeOsGlass.borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withValues(
              alpha: theme.isDark ? 0.32 : 0.06,
            ),
            blurRadius: isSecondary ? 14 : 22,
            offset: Offset(0, isSecondary ? 4 : 8),
            spreadRadius: -3,
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return card;
    return LifeOsPressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      child: card,
    );
  }
}

/// Frosted rounded shortcut tile (16 dp radius) displayed in the Dashboard
/// quick-access strip (Tasks, Goals, Habits, Studio) and Content Studio Quick
/// Actions row.
class LifeOsShortcutTile extends StatelessWidget {
  const LifeOsShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.useGlass = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool useGlass;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          icon,
          size: LifeOsSpacing.iconSize,
          color: iconColor ?? theme.textPrimary,
        ),
        const SizedBox(height: LifeOsSpacing.sm),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LifeOsTypography.caption.copyWith(
            fontSize: 12.5,
            color: theme.textPrimary,
          ),
        ),
      ],
    );

    return LifeOsPressable(
      onTap: onTap,
      semanticLabel: label,
      child: useGlass
          ? LiquidGlassSurface(
              variant: LiquidGlassVariant.shortcut,
              borderRadius: LifeOsRadii.secondaryCardRadius,
              padding: const EdgeInsets.symmetric(
                horizontal: LifeOsSpacing.sm,
                vertical: 14,
              ),
              child: content,
            )
          : LifeOsCard(
              isSecondary: true,
              padding: const EdgeInsets.symmetric(
                horizontal: LifeOsSpacing.sm,
                vertical: 14,
              ),
              child: content,
            ),
    );
  }
}

/// Priority semantic level shared across Tasks, Goals, Titles, and Scripts.
enum LifeOsPriority { high, medium, low }

/// Compact tinted priority badge pill (High / Medium / Low).
class LifeOsPriorityBadge extends StatelessWidget {
  const LifeOsPriorityBadge({
    super.key,
    required this.priority,
  });

  final LifeOsPriority priority;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final (String label, Color fg, Color bg) = switch (priority) {
      LifeOsPriority.high => ('High', theme.red, theme.redSoft),
      LifeOsPriority.medium => ('Medium', theme.accent, theme.accentSoft),
      LifeOsPriority.low => ('Low', theme.emerald, theme.emeraldSoft),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: LifeOsRadii.pillRadius,
      ),
      child: Text(
        label,
        style: LifeOsTypography.caption.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Priority section header with semantic vertical bar, count pill, and optional
/// collapse chevron (matching Tasks screen specification).
class LifeOsPrioritySectionHeader extends StatelessWidget {
  const LifeOsPrioritySectionHeader({
    super.key,
    required this.title,
    required this.count,
    required this.priority,
    this.isExpanded = true,
    this.onToggle,
  });

  final String title;
  final int count;
  final LifeOsPriority priority;
  final bool isExpanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final Color barColor = switch (priority) {
      LifeOsPriority.high => theme.red,
      LifeOsPriority.medium => theme.amber,
      LifeOsPriority.low => theme.emerald,
    };

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: LifeOsSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: LifeOsRadii.pillRadius,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: LifeOsTypography.cardTitle.copyWith(
              color: theme.textPrimary,
            ),
          ),
          const SizedBox(width: LifeOsSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: theme.secondarySurface,
              borderRadius: LifeOsRadii.pillRadius,
            ),
            child: Text(
              '$count',
              style: LifeOsTypography.caption.copyWith(
                color: theme.textSecondary,
                fontFeatures: LifeOsTypography.tabularFigures,
              ),
            ),
          ),
          const Spacer(),
          if (onToggle != null)
            Icon(
              isExpanded ? LucideIcons.chevronDown : LucideIcons.chevronRight,
              size: 18,
              color: theme.textSecondary,
            ),
        ],
      ),
    );

    if (onToggle == null) return row;
    return LifeOsPressable(
      onTap: onToggle,
      semanticLabel: '$title, $count items',
      child: row,
    );
  }
}
