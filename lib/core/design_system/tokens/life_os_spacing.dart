import 'package:flutter/widgets.dart';

/// 4dp layout grid, exact geometry tokens, radii, and responsive breakpoints.
///
/// Mirrors Section 10E measurements identically across Light and Dark modes.
abstract final class LifeOsSpacing {
  // Base 4dp grid
  static const double unit = 4;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double cardPadding = 16;
  static const double screenMargin = 20;
  static const double sectionGap = 24;
  static const double xl = 32;
  static const double xxl = 40;

  // Component heights & interactive targets
  static const double buttonHeight = 50;
  static const double secondaryButtonHeight = 44;
  static const double iconButtonSize = 44;
  static const double minTouchTarget = 44;
  static const double iconSize = 24;
  static const double iconSizeSmall = 18;
  static const double fabSize = 56;
  static const double bottomNavHeight = 68;
  static const double checkboxSize = 24;
  static const double switchWidth = 52;
  static const double switchHeight = 32;
  static const double segmentedHeight = 38;
  static const double progressBarHeight = 8;
  static const double progressRingSize = 64;

  // Desktop navigation rail geometry
  static const double desktopRailExpanded = 260;
  static const double desktopRailCollapsed = 78;
  static const double desktopMaxContentWidth = 1240;

  // Responsive breakpoints (logical dp)
  static const double mobileBreakpoint = 720;
  static const double desktopBreakpoint = 1100;

  // Shared edge insets
  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: screenMargin,
  );
  static const EdgeInsets cardInsets = EdgeInsets.all(cardPadding);
}

/// Canonical rounded corner radii for Life OS.
abstract final class LifeOsRadii {
  static const double smallControl = 12;
  static const double secondaryCard = 16;
  static const double mainCard = 22;
  static const double navigation = 32;
  static const double pill = 999;

  static const BorderRadius smallControlRadius = BorderRadius.all(
    Radius.circular(smallControl),
  );
  static const BorderRadius secondaryCardRadius = BorderRadius.all(
    Radius.circular(secondaryCard),
  );
  static const BorderRadius mainCardRadius = BorderRadius.all(
    Radius.circular(mainCard),
  );
  static const BorderRadius navigationRadius = BorderRadius.all(
    Radius.circular(navigation),
  );
  static const BorderRadius pillRadius = BorderRadius.all(
    Radius.circular(pill),
  );
}

/// Liquid Glass blur sigma targets (Section 10H).
abstract final class LifeOsGlass {
  /// Navigation capsule / rail / overlay backdrop blur (20–28 dp target).
  static const double navigationBlur = 24;

  /// Compact interactive controls / shortcut tiles / segmented bars (16–22 dp target).
  static const double controlBlur = 18;

  /// Modal sheets and floating popovers.
  static const double popoverBlur = 26;

  /// Subtle hairline border width (0.5–1 dp target).
  static const double borderWidth = 1.0;
}

/// Responsive device layout class derived from viewport width.
enum LifeOsLayoutClass {
  mobile,
  tablet,
  desktop;

  static LifeOsLayoutClass fromWidth(double width) {
    if (width < LifeOsSpacing.mobileBreakpoint) {
      return LifeOsLayoutClass.mobile;
    }
    if (width < LifeOsSpacing.desktopBreakpoint) {
      return LifeOsLayoutClass.tablet;
    }
    return LifeOsLayoutClass.desktop;
  }

  bool get usesSidebarNavigation => this != LifeOsLayoutClass.mobile;
}
