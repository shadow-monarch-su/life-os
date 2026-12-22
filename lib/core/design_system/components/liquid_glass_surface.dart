import 'dart:ui';

import 'package:flutter/widgets.dart';

import '../theme/life_os_theme.dart';
import '../tokens/life_os_spacing.dart';

/// Semantic Liquid Glass material tiers following Section 10H.
///
/// Reserve Liquid Glass for floating navigation, toolbars, controls, shortcut
/// tiles over atmospheric backgrounds, and overlays — never stack blurs or
/// apply heavy glass to dense scrolling content cards.
enum LiquidGlassVariant {
  /// Floating navigation bars and desktop rails (24 dp blur).
  navigation,

  /// Compact interactive controls, segmented bars, icon buttons (18 dp blur).
  control,

  /// Hero frosted shortcut tiles sitting over atmospheric backdrop (18 dp blur).
  shortcut,

  /// Popovers, menus, and bottom sheets (26 dp blur).
  overlay,
}

/// Restrained iOS-inspired Liquid Glass container with adaptive light/dark
/// specular top-edge highlight, soft diffuse shadow, and automatic fallback
/// when Reduce Transparency or OS High Contrast is active.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.control,
    this.borderRadius = LifeOsRadii.secondaryCardRadius,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.tintOverride,
    this.showShadow = true,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Color? tintOverride;
  final bool showShadow;

  double get _blurSigma {
    return switch (variant) {
      LiquidGlassVariant.navigation => LifeOsGlass.navigationBlur,
      LiquidGlassVariant.control => LifeOsGlass.controlBlur,
      LiquidGlassVariant.shortcut => LifeOsGlass.controlBlur,
      LiquidGlassVariant.overlay => LifeOsGlass.popoverBlur,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final disableGlass =
        theme.reduceTransparency || MediaQuery.highContrastOf(context);

    final Color fillColor = tintOverride ??
        switch (variant) {
          LiquidGlassVariant.navigation => theme.glassNavFill,
          LiquidGlassVariant.control => theme.glassControlFill,
          LiquidGlassVariant.shortcut => theme.glassControlFill,
          LiquidGlassVariant.overlay => theme.glassOverlayFill,
        };

    final Color effectiveFill = disableGlass
        ? (theme.isDark ? theme.elevatedSurface : theme.surface)
        : fillColor;

    final List<BoxShadow> shadows = showShadow
        ? [
            BoxShadow(
              color: theme.shadowColor,
              blurRadius: variant == LiquidGlassVariant.navigation ? 28 : 16,
              offset: Offset(
                0,
                variant == LiquidGlassVariant.navigation ? 10 : 6,
              ),
              spreadRadius: -2,
            ),
          ]
        : const [];

    final Widget surfaceContent = CustomPaint(
      foregroundPainter: _SpecularBorderPainter(
        borderRadius: borderRadius,
        topColor: theme.glassBorderTop,
        bottomColor: theme.glassBorderBottom,
        strokeWidth: LifeOsGlass.borderWidth,
      ),
      child: Container(
        width: width,
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          color: effectiveFill,
          gradient: disableGlass
              ? null
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(
                      Color.fromRGBO(255, 255, 255, theme.isDark ? 0.08 : 0.24),
                      effectiveFill,
                    ),
                    effectiveFill,
                  ],
                ),
        ),
        child: child,
      ),
    );

    final Widget clipped = ClipRRect(
      borderRadius: borderRadius,
      child: disableGlass
          ? surfaceContent
          : BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: _blurSigma,
                sigmaY: _blurSigma,
              ),
              child: surfaceContent,
            ),
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: shadows,
      ),
      child: clipped,
    );
  }
}

/// Draws a subtle top-lit 1dp specular hairline around a rounded Liquid Glass
/// surface to convey authentic edge refraction without harsh neon outlines.
class _SpecularBorderPainter extends CustomPainter {
  const _SpecularBorderPainter({
    required this.borderRadius,
    required this.topColor,
    required this.bottomColor,
    required this.strokeWidth,
  });

  final BorderRadius borderRadius;
  final Color topColor;
  final Color bottomColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect).deflate(strokeWidth / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(rect);

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularBorderPainter oldDelegate) {
    return oldDelegate.borderRadius != borderRadius ||
        oldDelegate.topColor != topColor ||
        oldDelegate.bottomColor != bottomColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
