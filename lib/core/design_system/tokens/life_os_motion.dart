import 'package:flutter/widgets.dart';

/// Consistent motion timing and reduced-motion helpers (Section 10I).
abstract final class LifeOsMotion {
  /// Press / tap tactile feedback (120–160 ms target).
  static const Duration pressFeedback = Duration(milliseconds: 140);

  /// Screen and modal transitions (200–280 ms target).
  static const Duration screenTransition = Duration(milliseconds: 240);

  /// Progress bar, ring, and segmented indicator animations.
  static const Duration progress = Duration(milliseconds: 380);

  /// Standard Apple-inspired smooth deceleration curve.
  static const Curve standardCurve = Curves.easeOutCubic;

  /// Subtle spring-like settle curve for controls and segmented pills.
  static const Curve springCurve = Curves.easeOutBack;

  /// Subtle press scale factor for tactile cards, pills, and buttons.
  static const double pressScale = 0.97;

  /// Collapses motion duration to zero when OS reduced-motion is enabled.
  static Duration effectiveDuration(
    BuildContext context,
    Duration duration,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return duration;
  }

  /// Returns linear curve under reduced motion to prevent spring overshoot.
  static Curve effectiveCurve(BuildContext context, Curve curve) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Curves.linear;
    }
    return curve;
  }
}
