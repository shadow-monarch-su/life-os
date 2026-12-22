import 'package:flutter/widgets.dart';

import '../theme/life_os_theme.dart';
import '../tokens/life_os_colors.dart';

/// Vector-crisp atmospheric mountain horizon backdrop behind the Dashboard hero.
///
/// Renders soft cool-blue misty morning ridges in Light mode and deep midnight
/// charcoal ridges with a subtle distant dusk glow in Dark mode, fading cleanly
/// into the base canvas color below.
class AtmosphericMountainBackdrop extends StatelessWidget {
  const AtmosphericMountainBackdrop({
    super.key,
    this.height = 310,
  });

  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return IgnorePointer(
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _MountainAtmospherePainter(
              isDark: theme.isDark,
              canvasColor: theme.background,
            ),
          ),
        ),
      ),
    );
  }
}

class _MountainAtmospherePainter extends CustomPainter {
  const _MountainAtmospherePainter({
    required this.isDark,
    required this.canvasColor,
  });

  final bool isDark;
  final Color canvasColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Sky vertical gradient
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.45, 0.78, 1.0],
        colors: isDark
            ? [
                LifeOsColors.darkSkyTop,
                LifeOsColors.darkSkyMid,
                LifeOsColors.darkBackground,
                canvasColor,
              ]
            : [
                LifeOsColors.lightSkyTop,
                LifeOsColors.lightSkyMid,
                LifeOsColors.lightBackground,
                canvasColor,
              ],
      ).createShader(rect);
    canvas.drawRect(rect, skyPaint);

    // 2. Soft horizon glow centered slightly to the right (matching mockups)
    final glowCenter = Offset(size.width * 0.72, size.height * 0.56);
    final glowRadius = size.width * 0.52;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: isDark
            ? [
                LifeOsColors.darkHorizonCore.withValues(alpha: 0.42),
                LifeOsColors.darkHorizonGlow.withValues(alpha: 0.28),
                const Color(0x00000000),
              ]
            : [
                LifeOsColors.lightHorizonGlow.withValues(alpha: 0.85),
                const Color(0x33FFFFFF),
                const Color(0x00FFFFFF),
              ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius));
    canvas.drawRect(rect, glowPaint);

    // 3. Far mountain range silhouette
    final farPath = Path()
      ..moveTo(0, size.height * 0.70)
      ..lineTo(size.width * 0.14, size.height * 0.62)
      ..lineTo(size.width * 0.28, size.height * 0.66)
      ..lineTo(size.width * 0.46, size.height * 0.57)
      ..lineTo(size.width * 0.60, size.height * 0.63)
      ..lineTo(size.width * 0.78, size.height * 0.52)
      ..lineTo(size.width * 0.90, size.height * 0.44)
      ..lineTo(size.width, size.height * 0.49)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final farPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                LifeOsColors.darkMountainFar.withValues(alpha: 0.82),
                LifeOsColors.darkBackground,
              ]
            : [
                LifeOsColors.lightMountainFar.withValues(alpha: 0.78),
                LifeOsColors.lightBackground,
              ],
      ).createShader(
        Rect.fromLTWH(0, size.height * 0.42, size.width, size.height * 0.58),
      );
    canvas.drawPath(farPath, farPaint);

    // 4. Mid mountain range
    final midPath = Path()
      ..moveTo(0, size.height * 0.76)
      ..lineTo(size.width * 0.22, size.height * 0.67)
      ..lineTo(size.width * 0.39, size.height * 0.72)
      ..lineTo(size.width * 0.56, size.height * 0.60)
      ..lineTo(size.width * 0.70, size.height * 0.66)
      ..lineTo(size.width * 0.87, size.height * 0.55)
      ..lineTo(size.width, size.height * 0.61)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final midPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? [
                LifeOsColors.darkMountainMid.withValues(alpha: 0.92),
                canvasColor,
              ]
            : [
                LifeOsColors.lightMountainMid.withValues(alpha: 0.62),
                canvasColor,
              ],
      ).createShader(
        Rect.fromLTWH(0, size.height * 0.54, size.width, size.height * 0.46),
      );
    canvas.drawPath(midPath, midPaint);

    // 5. Near subtle ridge fading seamlessly into scaffold canvas
    final nearPath = Path()
      ..moveTo(0, size.height * 0.80)
      ..lineTo(size.width * 0.30, size.height * 0.74)
      ..lineTo(size.width * 0.52, size.height * 0.79)
      ..lineTo(size.width * 0.80, size.height * 0.68)
      ..lineTo(size.width, size.height * 0.73)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final nearPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.68, 1.0],
        colors: isDark
            ? [
                LifeOsColors.darkMountainNear.withValues(alpha: 0.96),
                canvasColor,
                canvasColor,
              ]
            : [
                LifeOsColors.lightMountainNear.withValues(alpha: 0.34),
                canvasColor.withValues(alpha: 0.95),
                canvasColor,
              ],
      ).createShader(
        Rect.fromLTWH(0, size.height * 0.66, size.width, size.height * 0.34),
      );
    canvas.drawPath(nearPath, nearPaint);
  }

  @override
  bool shouldRepaint(covariant _MountainAtmospherePainter oldDelegate) {
    return oldDelegate.isDark != isDark ||
        oldDelegate.canvasColor != canvasColor;
  }
}
