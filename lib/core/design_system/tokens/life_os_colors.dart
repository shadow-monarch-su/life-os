import 'dart:ui';

/// Canonical Light and Dark color tokens for Life OS.
///
/// Follows the Section 10 Apple-inspired iOS Liquid Glass specification and
/// approved Light + Dark visual direction with restrained, intentional color.
abstract final class LifeOsColors {
  // ---------------------------------------------------------------------------
  // Light Mode Palette
  // ---------------------------------------------------------------------------
  static const Color lightBackground = Color(0xFFF2F2F7);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSecondarySurface = Color(0xFFE5E5EA);
  static const Color lightElevatedSurface = Color(0xFFFAFAFC);
  static const Color lightTextPrimary = Color(0xFF1C1C1E);
  static const Color lightTextSecondary = Color(0xFF636366);
  static const Color lightTextTertiary = Color(0xFF8E8E93);
  static const Color lightAccentBlue = Color(0xFF007AFF);
  static const Color lightAccentBlueDeep = Color(0xFF0062D6);
  static const Color lightAccentBlueSoft = Color(0xFFE5F1FF);
  static const Color lightDivider = Color(0x1A1C1C1E); // 10% charcoal hairline

  // Light Liquid Glass overlays
  static const Color lightGlassNavFill = Color(0xC2FFFFFF); // ~76% frosted white
  static const Color lightGlassControlFill = Color(0xB8FFFFFF); // ~72% frosted white
  static const Color lightGlassOverlayFill = Color(0xCCFFFFFF); // ~80% frosted white
  static const Color lightGlassBorderTop = Color(0xEBFFFFFF); // bright top specular
  static const Color lightGlassBorderBottom = Color(0x331C1C1E);
  static const Color lightCardBorder = Color(0x14000000);
  static const Color lightShadow = Color(0x140E1726);

  // Light Semantic Palette
  static const Color lightEmerald = Color(0xFF34C759);
  static const Color lightEmeraldSoft = Color(0x1F34C759);
  static const Color lightAmber = Color(0xFFFF9F0A);
  static const Color lightAmberSoft = Color(0x21FF9F0A);
  static const Color lightRed = Color(0xFFFF3B30);
  static const Color lightRedSoft = Color(0x1CFF3B30);
  static const Color lightCyan = Color(0xFF0099CC);
  static const Color lightIndigo = Color(0xFF5856D6);

  // Light Atmospheric Dawn Mountain Backdrop
  static const Color lightSkyTop = Color(0xFFDDE7F6);
  static const Color lightSkyMid = Color(0xFFEAEFF8);
  static const Color lightHorizonGlow = Color(0xFFF7EFEA);
  static const Color lightMountainFar = Color(0xFFC0CEE3);
  static const Color lightMountainMid = Color(0xFF9EB3D0);
  static const Color lightMountainNear = Color(0xFF86A0C4);

  // ---------------------------------------------------------------------------
  // Dark Mode Palette (Refined Graphite & Charcoal — never flat black + neon)
  // ---------------------------------------------------------------------------
  static const Color darkBackground = Color(0xFF090B10);
  static const Color darkSurface = Color(0xFF191D27);
  static const Color darkElevatedSurface = Color(0xFF242A37);
  static const Color darkSecondarySurface = Color(0xFF2C3345);
  static const Color darkTextPrimary = Color(0xFFF5F5F7);
  static const Color darkTextSecondary = Color(0xFFAEB4C0);
  static const Color darkTextTertiary = Color(0xFF7B8394);
  static const Color darkAccentBlue = Color(0xFF0A84FF);
  static const Color darkAccentBlueDeep = Color(0xFF0066D9);
  static const Color darkAccentBlueSoft = Color(0x2B0A84FF);
  static const Color darkDivider = Color(0x1AFFFFFF); // 10% subtle specular line

  // Dark Liquid Glass overlays
  static const Color darkGlassNavFill = Color(0xB3171B26); // ~70% layered graphite
  static const Color darkGlassControlFill = Color(0xAD1E2432); // ~68% charcoal glass
  static const Color darkGlassOverlayFill = Color(0xCC191D27); // ~80% deep glass
  static const Color darkGlassBorderTop = Color(0x33FFFFFF); // soft top reflection
  static const Color darkGlassBorderBottom = Color(0x0DFFFFFF);
  static const Color darkCardBorder = Color(0x1AFFFFFF);
  static const Color darkShadow = Color(0x66000000);

  // Dark Semantic Palette
  static const Color darkEmerald = Color(0xFF30D158);
  static const Color darkEmeraldSoft = Color(0x2430D158);
  static const Color darkAmber = Color(0xFFFFD60A);
  static const Color darkAmberSoft = Color(0x24FFD60A);
  static const Color darkRed = Color(0xFFFF453A);
  static const Color darkRedSoft = Color(0x24FF453A);
  static const Color darkCyan = Color(0xFF5AC8FA);
  static const Color darkIndigo = Color(0xFF6E6CE8);

  // Dark Atmospheric Midnight Dusk Mountain Backdrop
  static const Color darkSkyTop = Color(0xFF0A0E18);
  static const Color darkSkyMid = Color(0xFF182238);
  static const Color darkHorizonGlow = Color(0xFF473D4A);
  static const Color darkHorizonCore = Color(0xFFB59A84);
  static const Color darkMountainFar = Color(0xFF253048);
  static const Color darkMountainMid = Color(0xFF192133);
  static const Color darkMountainNear = Color(0xFF101521);
}
