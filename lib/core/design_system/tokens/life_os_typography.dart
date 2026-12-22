import 'package:flutter/widgets.dart';

/// Bundled offline Inter Variable typography scale with SF-inspired hierarchy.
///
/// Honors accessibility text scaling automatically through Flutter's
/// `MediaQuery.textScalerOf(context)`.
abstract final class LifeOsTypography {
  static const String fontFamily = 'Inter';

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  /// 34 sp Semibold — Page hero titles & greeting emphasis.
  static const TextStyle largeTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 34,
    fontWeight: FontWeight.w600,
    height: 1.15,
    letterSpacing: -0.7,
    fontVariations: [FontVariation('wght', 650)],
  );

  /// 28 sp Semibold — Prominent metric readouts and modal titles.
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: -0.5,
    fontVariations: [FontVariation('wght', 620)],
  );

  /// 22 sp Semibold — Section headers (e.g. Today, Active Projects).
  static const TextStyle sectionTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 1.24,
    letterSpacing: -0.35,
    fontVariations: [FontVariation('wght', 600)],
  );

  /// 17 sp Semibold — Card titles & prominent controls.
  static const TextStyle cardTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
    letterSpacing: -0.2,
    fontVariations: [FontVariation('wght', 600)],
  );

  /// 16 sp Regular — Primary readable body copy.
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: -0.1,
    fontVariations: [FontVariation('wght', 400)],
  );

  /// 16 sp Medium — List row labels & emphasized body items.
  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.38,
    letterSpacing: -0.15,
    fontVariations: [FontVariation('wght', 520)],
  );

  /// 14 sp Regular — Supporting metadata & subtitles.
  static const TextStyle secondary = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.38,
    letterSpacing: -0.05,
    fontVariations: [FontVariation('wght', 420)],
  );

  /// 12 sp Medium — Badges, chips, captions, navigation labels.
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: 0.0,
    fontVariations: [FontVariation('wght', 520)],
  );

  /// Tabular numeric metric style (for progress rings, streaks, timers).
  static TextStyle metric({
    double fontSize = 26,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: 1.12,
      letterSpacing: -0.6,
      fontFeatures: tabularFigures,
      fontVariations: [FontVariation('wght', fontWeight == FontWeight.w700 ? 700 : 600)],
      color: color,
    );
  }
}
