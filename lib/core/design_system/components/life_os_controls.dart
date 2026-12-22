import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/life_os_theme.dart';
import '../tokens/life_os_motion.dart';
import '../tokens/life_os_spacing.dart';
import '../tokens/life_os_typography.dart';
import 'life_os_buttons.dart';
import 'liquid_glass_surface.dart';

/// 24 dp animated circular or rounded checkbox with 44 x 44 dp minimum touch
/// target padding for effortless mobile tapping and desktop precision.
class LifeOsCheckbox extends StatelessWidget {
  const LifeOsCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    this.circular = true,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool circular;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.pressFeedback,
    );

    return Semantics(
      checked: value,
      enabled: onChanged != null,
      label: semanticLabel,
      child: LifeOsPressable(
        isButton: false,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: SizedBox(
          width: LifeOsSpacing.minTouchTarget,
          height: LifeOsSpacing.minTouchTarget,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              curve: LifeOsMotion.effectiveCurve(
                context,
                LifeOsMotion.standardCurve,
              ),
              width: LifeOsSpacing.checkboxSize,
              height: LifeOsSpacing.checkboxSize,
              decoration: BoxDecoration(
                shape: circular ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: circular ? null : BorderRadius.circular(7),
                color: value ? theme.accent : const Color(0x00000000),
                border: Border.all(
                  color: value
                      ? theme.accent
                      : theme.textTertiary.withValues(alpha: 0.7),
                  width: value ? 0 : 1.75,
                ),
              ),
              child: AnimatedScale(
                scale: value ? 1.0 : 0.0,
                duration: duration,
                curve: LifeOsMotion.effectiveCurve(
                  context,
                  LifeOsMotion.springCurve,
                ),
                child: const Center(
                  child: Icon(
                    LucideIcons.check,
                    size: 14,
                    color: Color(0xFFFFFFFF),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 52 x 32 dp iOS-inspired toggle switch with crisp circular thumb.
class LifeOsSwitch extends StatelessWidget {
  const LifeOsSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.pressFeedback,
    );

    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      label: semanticLabel,
      child: LifeOsPressable(
        isButton: false,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: AnimatedContainer(
            duration: duration,
            curve: LifeOsMotion.effectiveCurve(
              context,
              LifeOsMotion.standardCurve,
            ),
            width: LifeOsSpacing.switchWidth,
            height: LifeOsSpacing.switchHeight,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              borderRadius: LifeOsRadii.pillRadius,
              color: value ? theme.accent : theme.secondarySurface,
              border: Border.all(
                color: value ? theme.accent : theme.cardBorder,
                width: 0.75,
              ),
            ),
            child: AnimatedAlign(
              duration: duration,
              curve: LifeOsMotion.effectiveCurve(
                context,
                LifeOsMotion.standardCurve,
              ),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 27,
                height: 27,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFFFFF),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x2E000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Segment option model for [LifeOsSegmentedControl].
@immutable
class LifeOsSegment<T> {
  const LifeOsSegment({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Liquid Glass segmented pill control (38 dp height) matching Tasks
/// (`Today | Upcoming | All`) and Light/Dark appearance switchers.
class LifeOsSegmentedControl<T> extends StatelessWidget {
  const LifeOsSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final List<LifeOsSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.screenTransition,
    );

    return LiquidGlassSurface(
      variant: LiquidGlassVariant.control,
      borderRadius: LifeOsRadii.pillRadius,
      padding: const EdgeInsets.all(3),
      showShadow: false,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final segment in segments)
            Expanded(
              child: LifeOsPressable(
                onTap: () => onChanged(segment.value),
                semanticLabel: segment.label,
                child: AnimatedContainer(
                  duration: duration,
                  curve: LifeOsMotion.effectiveCurve(
                    context,
                    LifeOsMotion.standardCurve,
                  ),
                  constraints: const BoxConstraints(
                    minHeight: LifeOsSpacing.segmentedHeight,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: LifeOsRadii.pillRadius,
                    color: segment.value == selected
                        ? theme.accentSoft
                        : const Color(0x00000000),
                    border: segment.value == selected
                        ? Border.all(
                            color: theme.accent.withValues(
                              alpha: theme.isDark ? 0.35 : 0.25,
                            ),
                            width: 0.75,
                          )
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (segment.icon != null) ...[
                        Icon(
                          segment.icon,
                          size: 16,
                          color: segment.value == selected
                              ? theme.accent
                              : theme.textSecondary,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          segment.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LifeOsTypography.secondary.copyWith(
                            fontWeight: segment.value == selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: segment.value == selected
                                ? theme.accent
                                : theme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Interactive pill filter chip used for dynamic channels, tags, and categories.
class LifeOsFilterChip extends StatelessWidget {
  const LifeOsFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingIcon,
    this.leadingIconColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? leadingIcon;
  final Color? leadingIconColor;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.pressFeedback,
    );

    return LifeOsPressable(
      onTap: onTap,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: duration,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: LifeOsRadii.pillRadius,
          color: selected ? theme.accentSoft : theme.surface,
          border: Border.all(
            color: selected
                ? theme.accent.withValues(alpha: 0.55)
                : theme.cardBorder,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leadingIcon != null) ...[
              Icon(
                leadingIcon,
                size: 16,
                color: leadingIconColor ??
                    (selected ? theme.accent : theme.textSecondary),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: LifeOsTypography.secondary.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? theme.accent : theme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
