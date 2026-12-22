import 'package:flutter/widgets.dart';

import '../theme/life_os_theme.dart';
import '../tokens/life_os_colors.dart';

/// Signature Life OS rounded squircle brand icon with smooth white wave mark.
class LifeOsLogoMark extends StatelessWidget {
  const LifeOsLogoMark({
    super.key,
    this.size = 38,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final radius = size * 0.28;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.isDark
                ? const Color(0xFF289BFF)
                : const Color(0xFF2196FF),
            theme.isDark
                ? LifeOsColors.darkAccentBlueDeep
                : LifeOsColors.lightAccentBlueDeep,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: theme.accent.withValues(alpha: theme.isDark ? 0.38 : 0.28),
            blurRadius: size * 0.32,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _LifeOsWavePainter(),
      ),
    );
  }
}

class _LifeOsWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.135;
    final paint = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.22, size.height * 0.56)
      ..cubicTo(
        size.width * 0.35,
        size.height * 0.34,
        size.width * 0.47,
        size.height * 0.38,
        size.width * 0.52,
        size.height * 0.52,
      )
      ..cubicTo(
        size.width * 0.58,
        size.height * 0.66,
        size.width * 0.70,
        size.height * 0.62,
        size.width * 0.78,
        size.height * 0.44,
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
