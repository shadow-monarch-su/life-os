import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/life_os_theme.dart';
import '../tokens/life_os_motion.dart';
import '../tokens/life_os_spacing.dart';
import '../tokens/life_os_typography.dart';

/// Smooth animated circular progress ring with rounded stroke caps and crisp
/// tabular percentage readout (matching Dashboard Today card & Tasks progress).
class LifeOsProgressRing extends StatelessWidget {
  const LifeOsProgressRing({
    super.key,
    required this.progress,
    this.size = LifeOsSpacing.progressRingSize,
    this.strokeWidth = 6.5,
    this.activeColor,
    this.trackColor,
    this.labelOverride,
  });

  /// Normalized completion value in `[0.0, 1.0]`.
  final double progress;
  final double size;
  final double strokeWidth;
  final Color? activeColor;
  final Color? trackColor;
  final String? labelOverride;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final clamped = progress.clamp(0.0, 1.0);
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.progress,
    );

    return Semantics(
      label: 'Progress ${(clamped * 100).round()} percent',
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: clamped),
          duration: duration,
          curve: LifeOsMotion.effectiveCurve(
            context,
            LifeOsMotion.standardCurve,
          ),
          builder: (context, animatedValue, _) {
            final pctText = labelOverride ?? '${(animatedValue * 100).round()}%';
            return CustomPaint(
              painter: _ProgressRingPainter(
                progress: animatedValue,
                strokeWidth: strokeWidth,
                activeColor: activeColor ?? theme.accent,
                trackColor: trackColor ?? theme.secondarySurface,
              ),
              child: Center(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.25,
                  child: Text(
                    pctText,
                    maxLines: 1,
                    style: LifeOsTypography.metric(
                      fontSize: size * 0.25,
                      fontWeight: FontWeight.w700,
                      color: theme.textPrimary,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  const _ProgressRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.001) return;

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final sweepAngle = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Sleek horizontal pill progress bar (8 dp height) used across Goals, Habits,
/// Content Studio projects, Watchlist episodes, and Deep Voice stats.
class LifeOsProgressBar extends StatelessWidget {
  const LifeOsProgressBar({
    super.key,
    required this.progress,
    this.height = LifeOsSpacing.progressBarHeight,
    this.activeColor,
    this.trackColor,
  });

  /// Normalized value in `[0.0, 1.0]`.
  final double progress;
  final double height;
  final Color? activeColor;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final clamped = progress.clamp(0.0, 1.0);
    final duration = LifeOsMotion.effectiveDuration(
      context,
      LifeOsMotion.progress,
    );

    return Semantics(
      label: 'Progress ${(clamped * 100).round()} percent',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 120.0;
          return Container(
            height: height,
            width: width,
            decoration: BoxDecoration(
              color: trackColor ?? theme.secondarySurface,
              borderRadius: LifeOsRadii.pillRadius,
            ),
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: duration,
              curve: LifeOsMotion.effectiveCurve(
                context,
                LifeOsMotion.standardCurve,
              ),
              width: clamped == 0 ? 0 : math.max(height, width * clamped),
              height: height,
              decoration: BoxDecoration(
                color: activeColor ?? theme.accent,
                borderRadius: LifeOsRadii.pillRadius,
              ),
            ),
          );
        },
      ),
    );
  }
}
