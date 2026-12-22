import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' show Tooltip;

import '../theme/life_os_theme.dart';
import '../tokens/life_os_motion.dart';
import '../tokens/life_os_spacing.dart';
import '../tokens/life_os_typography.dart';
import 'liquid_glass_surface.dart';

/// Shared press-scale interaction wrapper providing 140ms tactile feedback
/// while respecting OS reduced-motion preferences.
class LifeOsPressable extends StatefulWidget {
  const LifeOsPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.isButton = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final bool isButton;

  @override
  State<LifeOsPressable> createState() => _LifeOsPressableState();
}

class _LifeOsPressableState extends State<LifeOsPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.pressFeedback,
    );

    return Semantics(
      button: widget.isButton,
      enabled: enabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: enabled ? (_) => _setPressed(true) : null,
          onTapUp: enabled ? (_) => _setPressed(false) : null,
          onTapCancel: enabled ? () => _setPressed(false) : null,
          child: AnimatedScale(
            scale: _pressed ? LifeOsMotion.pressScale : 1.0,
            duration: duration,
            curve: LifeOsMotion.effectiveCurve(
              context,
              LifeOsMotion.standardCurve,
            ),
            child: AnimatedOpacity(
              opacity: enabled ? 1.0 : 0.45,
              duration: duration,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Primary 50 dp pill CTA button with restrained accent blue depth.
class LifeOsPrimaryButton extends StatelessWidget {
  const LifeOsPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return LifeOsPressable(
      onTap: onPressed,
      semanticLabel: label,
      child: Container(
        height: LifeOsSpacing.buttonHeight,
        width: expanded ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          borderRadius: LifeOsRadii.pillRadius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(const Color(0x1EFFFFFF), theme.accent),
              theme.accentDeep,
            ],
          ),
          border: Border.all(
            color: const Color(0x33FFFFFF),
            width: 0.75,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.accent.withValues(alpha: theme.isDark ? 0.36 : 0.26),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: const Color(0xFFFFFFFF)),
              const SizedBox(width: LifeOsSpacing.sm),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LifeOsTypography.cardTitle.copyWith(
                  fontSize: 16,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Secondary 44 dp Liquid Glass pill button.
class LifeOsSecondaryButton extends StatelessWidget {
  const LifeOsSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return LifeOsPressable(
      onTap: onPressed,
      semanticLabel: label,
      child: LiquidGlassSurface(
        variant: LiquidGlassVariant.control,
        borderRadius: LifeOsRadii.pillRadius,
        height: LifeOsSpacing.secondaryButtonHeight,
        width: expanded ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        showShadow: false,
        child: Row(
          mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: theme.textPrimary),
              const SizedBox(width: LifeOsSpacing.sm),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LifeOsTypography.bodyMedium.copyWith(
                  fontSize: 15,
                  color: theme.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circular 44 x 44 dp Liquid Glass icon button (enforces Section 10E touch
/// target minimum).
class LifeOsGlassIconButton extends StatelessWidget {
  const LifeOsGlassIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.iconColor,
    this.size = LifeOsSpacing.iconButtonSize,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final Color? iconColor;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final effectiveSize =
        size < LifeOsSpacing.minTouchTarget ? LifeOsSpacing.minTouchTarget : size;
    return Tooltip(
      message: tooltip,
      child: LifeOsPressable(
        onTap: onPressed,
        semanticLabel: tooltip,
        child: LiquidGlassSurface(
          variant: LiquidGlassVariant.control,
          borderRadius: LifeOsRadii.pillRadius,
          width: effectiveSize,
          height: effectiveSize,
          showShadow: false,
          child: Center(
            child: Icon(
              icon,
              size: iconSize,
              color: iconColor ?? theme.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Elevated 56 dp circular accent-blue Floating Action Button (`+`) used inside
/// the floating Liquid Glass navigation capsule and screen quick actions.
class LifeOsFloatingAddButton extends StatelessWidget {
  const LifeOsFloatingAddButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Quick action',
    this.icon = LucideIcons.plus,
    this.size = LifeOsSpacing.fabSize,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return Tooltip(
      message: tooltip,
      child: LifeOsPressable(
        onTap: onPressed,
        semanticLabel: tooltip,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(const Color(0x28FFFFFF), theme.accent),
                theme.accentDeep,
              ],
            ),
            border: Border.all(
              color: const Color(0x4DFFFFFF),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: theme.accent.withValues(
                  alpha: theme.isDark ? 0.50 : 0.36,
                ),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Center(
            child: Icon(
              icon,
              size: 26,
              color: const Color(0xFFFFFFFF),
            ),
          ),
        ),
      ),
    );
  }
}
