import 'package:material_ui/material_ui.dart';

import '../tokens/life_os_colors.dart';
import '../tokens/life_os_spacing.dart';
import '../tokens/life_os_typography.dart';

/// Semantic theme extension carrying all Life OS adaptive tokens across
/// Light and Dark appearances with guaranteed identical geometry.
@immutable
class LifeOsThemeExtension extends ThemeExtension<LifeOsThemeExtension> {
  const LifeOsThemeExtension({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.elevatedSurface,
    required this.secondarySurface,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentDeep,
    required this.accentSoft,
    required this.emerald,
    required this.emeraldSoft,
    required this.amber,
    required this.amberSoft,
    required this.red,
    required this.redSoft,
    required this.cyan,
    required this.indigo,
    required this.divider,
    required this.cardBorder,
    required this.glassNavFill,
    required this.glassControlFill,
    required this.glassOverlayFill,
    required this.glassBorderTop,
    required this.glassBorderBottom,
    required this.shadowColor,
    required this.reduceTransparency,
  });

  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color elevatedSurface;
  final Color secondarySurface;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentDeep;
  final Color accentSoft;
  final Color emerald;
  final Color emeraldSoft;
  final Color amber;
  final Color amberSoft;
  final Color red;
  final Color redSoft;
  final Color cyan;
  final Color indigo;
  final Color divider;
  final Color cardBorder;
  final Color glassNavFill;
  final Color glassControlFill;
  final Color glassOverlayFill;
  final Color glassBorderTop;
  final Color glassBorderBottom;
  final Color shadowColor;
  final bool reduceTransparency;

  bool get isDark => brightness == Brightness.dark;

  static const LifeOsThemeExtension lightTokens = LifeOsThemeExtension(
    brightness: Brightness.light,
    background: LifeOsColors.lightBackground,
    surface: LifeOsColors.lightSurface,
    elevatedSurface: LifeOsColors.lightElevatedSurface,
    secondarySurface: LifeOsColors.lightSecondarySurface,
    textPrimary: LifeOsColors.lightTextPrimary,
    textSecondary: LifeOsColors.lightTextSecondary,
    textTertiary: LifeOsColors.lightTextTertiary,
    accent: LifeOsColors.lightAccentBlue,
    accentDeep: LifeOsColors.lightAccentBlueDeep,
    accentSoft: LifeOsColors.lightAccentBlueSoft,
    emerald: LifeOsColors.lightEmerald,
    emeraldSoft: LifeOsColors.lightEmeraldSoft,
    amber: LifeOsColors.lightAmber,
    amberSoft: LifeOsColors.lightAmberSoft,
    red: LifeOsColors.lightRed,
    redSoft: LifeOsColors.lightRedSoft,
    cyan: LifeOsColors.lightCyan,
    indigo: LifeOsColors.lightIndigo,
    divider: LifeOsColors.lightDivider,
    cardBorder: LifeOsColors.lightCardBorder,
    glassNavFill: LifeOsColors.lightGlassNavFill,
    glassControlFill: LifeOsColors.lightGlassControlFill,
    glassOverlayFill: LifeOsColors.lightGlassOverlayFill,
    glassBorderTop: LifeOsColors.lightGlassBorderTop,
    glassBorderBottom: LifeOsColors.lightGlassBorderBottom,
    shadowColor: LifeOsColors.lightShadow,
    reduceTransparency: false,
  );

  static const LifeOsThemeExtension darkTokens = LifeOsThemeExtension(
    brightness: Brightness.dark,
    background: LifeOsColors.darkBackground,
    surface: LifeOsColors.darkSurface,
    elevatedSurface: LifeOsColors.darkElevatedSurface,
    secondarySurface: LifeOsColors.darkSecondarySurface,
    textPrimary: LifeOsColors.darkTextPrimary,
    textSecondary: LifeOsColors.darkTextSecondary,
    textTertiary: LifeOsColors.darkTextTertiary,
    accent: LifeOsColors.darkAccentBlue,
    accentDeep: LifeOsColors.darkAccentBlueDeep,
    accentSoft: LifeOsColors.darkAccentBlueSoft,
    emerald: LifeOsColors.darkEmerald,
    emeraldSoft: LifeOsColors.darkEmeraldSoft,
    amber: LifeOsColors.darkAmber,
    amberSoft: LifeOsColors.darkAmberSoft,
    red: LifeOsColors.darkRed,
    redSoft: LifeOsColors.darkRedSoft,
    cyan: LifeOsColors.darkCyan,
    indigo: LifeOsColors.darkIndigo,
    divider: LifeOsColors.darkDivider,
    cardBorder: LifeOsColors.darkCardBorder,
    glassNavFill: LifeOsColors.darkGlassNavFill,
    glassControlFill: LifeOsColors.darkGlassControlFill,
    glassOverlayFill: LifeOsColors.darkGlassOverlayFill,
    glassBorderTop: LifeOsColors.darkGlassBorderTop,
    glassBorderBottom: LifeOsColors.darkGlassBorderBottom,
    shadowColor: LifeOsColors.darkShadow,
    reduceTransparency: false,
  );

  @override
  LifeOsThemeExtension copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? elevatedSurface,
    Color? secondarySurface,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? accent,
    Color? accentDeep,
    Color? accentSoft,
    Color? emerald,
    Color? emeraldSoft,
    Color? amber,
    Color? amberSoft,
    Color? red,
    Color? redSoft,
    Color? cyan,
    Color? indigo,
    Color? divider,
    Color? cardBorder,
    Color? glassNavFill,
    Color? glassControlFill,
    Color? glassOverlayFill,
    Color? glassBorderTop,
    Color? glassBorderBottom,
    Color? shadowColor,
    bool? reduceTransparency,
  }) {
    return LifeOsThemeExtension(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      secondarySurface: secondarySurface ?? this.secondarySurface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      accent: accent ?? this.accent,
      accentDeep: accentDeep ?? this.accentDeep,
      accentSoft: accentSoft ?? this.accentSoft,
      emerald: emerald ?? this.emerald,
      emeraldSoft: emeraldSoft ?? this.emeraldSoft,
      amber: amber ?? this.amber,
      amberSoft: amberSoft ?? this.amberSoft,
      red: red ?? this.red,
      redSoft: redSoft ?? this.redSoft,
      cyan: cyan ?? this.cyan,
      indigo: indigo ?? this.indigo,
      divider: divider ?? this.divider,
      cardBorder: cardBorder ?? this.cardBorder,
      glassNavFill: glassNavFill ?? this.glassNavFill,
      glassControlFill: glassControlFill ?? this.glassControlFill,
      glassOverlayFill: glassOverlayFill ?? this.glassOverlayFill,
      glassBorderTop: glassBorderTop ?? this.glassBorderTop,
      glassBorderBottom: glassBorderBottom ?? this.glassBorderBottom,
      shadowColor: shadowColor ?? this.shadowColor,
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
    );
  }

  @override
  LifeOsThemeExtension lerp(
    covariant ThemeExtension<LifeOsThemeExtension>? other,
    double t,
  ) {
    if (other is! LifeOsThemeExtension) return this;
    return LifeOsThemeExtension(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      secondarySurface: Color.lerp(secondarySurface, other.secondarySurface, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      emerald: Color.lerp(emerald, other.emerald, t)!,
      emeraldSoft: Color.lerp(emeraldSoft, other.emeraldSoft, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      red: Color.lerp(red, other.red, t)!,
      redSoft: Color.lerp(redSoft, other.redSoft, t)!,
      cyan: Color.lerp(cyan, other.cyan, t)!,
      indigo: Color.lerp(indigo, other.indigo, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      glassNavFill: Color.lerp(glassNavFill, other.glassNavFill, t)!,
      glassControlFill: Color.lerp(glassControlFill, other.glassControlFill, t)!,
      glassOverlayFill: Color.lerp(glassOverlayFill, other.glassOverlayFill, t)!,
      glassBorderTop: Color.lerp(glassBorderTop, other.glassBorderTop, t)!,
      glassBorderBottom: Color.lerp(glassBorderBottom, other.glassBorderBottom, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      reduceTransparency: t < 0.5 ? reduceTransparency : other.reduceTransparency,
    );
  }
}

/// Convenience accessor for Life OS semantic design tokens from BuildContext.
extension LifeOsThemeContext on BuildContext {
  LifeOsThemeExtension get lifeOs {
    final ext = Theme.of(this).extension<LifeOsThemeExtension>();
    assert(
      ext != null,
      'LifeOsThemeExtension not found in ThemeData. Use LifeOsTheme.light() or LifeOsTheme.dark().',
    );
    return ext ?? LifeOsThemeExtension.lightTokens;
  }
}

/// Builds matched Light and Dark [ThemeData] with identical geometry.
abstract final class LifeOsTheme {
  static ThemeData light({bool reduceTransparency = false}) {
    final tokens = LifeOsThemeExtension.lightTokens.copyWith(
      reduceTransparency: reduceTransparency,
    );
    return _buildTheme(tokens);
  }

  static ThemeData dark({bool reduceTransparency = false}) {
    final tokens = LifeOsThemeExtension.darkTokens.copyWith(
      reduceTransparency: reduceTransparency,
    );
    return _buildTheme(tokens);
  }

  static ThemeData _buildTheme(LifeOsThemeExtension tokens) {
    final isDark = tokens.isDark;
    final colorScheme = ColorScheme(
      brightness: tokens.brightness,
      primary: tokens.accent,
      onPrimary: const Color(0xFFFFFFFF),
      secondary: tokens.emerald,
      onSecondary: const Color(0xFFFFFFFF),
      error: tokens.red,
      onError: const Color(0xFFFFFFFF),
      surface: tokens.surface,
      onSurface: tokens.textPrimary,
      surfaceContainerHighest: tokens.elevatedSurface,
      outline: tokens.cardBorder,
      outlineVariant: tokens.divider,
    );

    final textTheme = TextTheme(
      displaySmall: LifeOsTypography.largeTitle.copyWith(color: tokens.textPrimary),
      headlineMedium: LifeOsTypography.title.copyWith(color: tokens.textPrimary),
      headlineSmall: LifeOsTypography.sectionTitle.copyWith(color: tokens.textPrimary),
      titleMedium: LifeOsTypography.cardTitle.copyWith(color: tokens.textPrimary),
      bodyLarge: LifeOsTypography.body.copyWith(color: tokens.textPrimary),
      bodyMedium: LifeOsTypography.secondary.copyWith(color: tokens.textSecondary),
      labelMedium: LifeOsTypography.caption.copyWith(color: tokens.textSecondary),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: tokens.brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.background,
      fontFamily: LifeOsTypography.fontFamily,
      textTheme: textTheme,
      dividerColor: tokens.divider,
      dividerTheme: DividerThemeData(
        color: tokens.divider,
        thickness: 0.75,
        space: 1,
      ),
      iconTheme: IconThemeData(
        color: tokens.textPrimary,
        size: LifeOsSpacing.iconSize,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? tokens.elevatedSurface : tokens.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: LifeOsSpacing.cardPadding,
          vertical: 14,
        ),
        hintStyle: LifeOsTypography.body.copyWith(color: tokens.textTertiary),
        border: OutlineInputBorder(
          borderRadius: LifeOsRadii.smallControlRadius,
          borderSide: BorderSide(color: tokens.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: LifeOsRadii.smallControlRadius,
          borderSide: BorderSide(color: tokens.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: LifeOsRadii.smallControlRadius,
          borderSide: BorderSide(color: tokens.accent, width: 1.5),
        ),
      ),
      splashFactory: InkSparkle.splashFactory,
      extensions: [tokens],
    );
  }
}
