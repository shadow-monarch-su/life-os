import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/design_system/design_system.dart';

void main() {
  group('LifeOsColors & Theme Tokens', () {
    test('Light mode tokens match Section 10C specification exactly', () {
      const light = LifeOsThemeExtension.lightTokens;
      expect(light.brightness, Brightness.light);
      expect(light.background, const Color(0xFFF2F2F7));
      expect(light.surface, const Color(0xFFFFFFFF));
      expect(light.secondarySurface, const Color(0xFFE5E5EA));
      expect(light.textPrimary, const Color(0xFF1C1C1E));
      expect(light.textSecondary, const Color(0xFF636366));
      expect(light.accent, const Color(0xFF007AFF));
    });

    test('Dark mode tokens match Section 10D specification exactly', () {
      const dark = LifeOsThemeExtension.darkTokens;
      expect(dark.brightness, Brightness.dark);
      expect(dark.background, const Color(0xFF090B10));
      expect(dark.surface, const Color(0xFF191D27));
      expect(dark.elevatedSurface, const Color(0xFF242A37));
      expect(dark.textPrimary, const Color(0xFFF5F5F7));
      expect(dark.textSecondary, const Color(0xFFAEB4C0));
      expect(dark.accent, const Color(0xFF0A84FF));
    });

    test('ThemeData light and dark share identical typography geometry', () {
      final lightTheme = LifeOsTheme.light();
      final darkTheme = LifeOsTheme.dark();

      expect(
        lightTheme.textTheme.displaySmall?.fontSize,
        darkTheme.textTheme.displaySmall?.fontSize,
      );
      expect(
        lightTheme.textTheme.headlineSmall?.fontSize,
        darkTheme.textTheme.headlineSmall?.fontSize,
      );
      expect(
        lightTheme.textTheme.bodyLarge?.fontSize,
        darkTheme.textTheme.bodyLarge?.fontSize,
      );
      expect(lightTheme.textTheme.displaySmall?.fontSize, 34);
      expect(lightTheme.textTheme.headlineSmall?.fontSize, 22);
      expect(lightTheme.textTheme.titleMedium?.fontSize, 17);
      expect(lightTheme.textTheme.bodyLarge?.fontSize, 16);
      expect(lightTheme.textTheme.bodyMedium?.fontSize, 14);
      expect(lightTheme.textTheme.labelMedium?.fontSize, 12);
    });

    test('LifeOsThemeExtension lerp interpolates smoothly between themes', () {
      const light = LifeOsThemeExtension.lightTokens;
      const dark = LifeOsThemeExtension.darkTokens;

      final mid = light.lerp(dark, 0.5);
      expect(mid.background, Color.lerp(light.background, dark.background, 0.5));
      expect(mid.accent, Color.lerp(light.accent, dark.accent, 0.5));
      expect(light.lerp(dark, 0.0).brightness, Brightness.light);
      expect(light.lerp(dark, 1.0).brightness, Brightness.dark);
    });
  });

  group('Geometry & Responsive Breakpoints', () {
    test('4dp grid and Section 10E measurements match spec', () {
      expect(LifeOsSpacing.unit, 4);
      expect(LifeOsSpacing.screenMargin, 20);
      expect(LifeOsSpacing.sectionGap, 24);
      expect(LifeOsSpacing.cardPadding, 16);
      expect(LifeOsRadii.mainCard, 22);
      expect(LifeOsRadii.secondaryCard, 16);
      expect(LifeOsRadii.smallControl, 12);
      expect(LifeOsRadii.navigation, 32);
      expect(LifeOsSpacing.buttonHeight, 50);
      expect(LifeOsSpacing.iconButtonSize, 44);
      expect(LifeOsSpacing.minTouchTarget, 44);
      expect(LifeOsSpacing.iconSize, 24);
      expect(LifeOsSpacing.fabSize, 56);
      expect(LifeOsSpacing.bottomNavHeight, 68);
    });

    test('Layout class classifies Android mobile, tablet, and Windows desktop', () {
      expect(LifeOsLayoutClass.fromWidth(390), LifeOsLayoutClass.mobile);
      expect(LifeOsLayoutClass.fromWidth(390).usesSidebarNavigation, isFalse);

      expect(LifeOsLayoutClass.fromWidth(820), LifeOsLayoutClass.tablet);
      expect(LifeOsLayoutClass.fromWidth(820).usesSidebarNavigation, isTrue);

      expect(LifeOsLayoutClass.fromWidth(1440), LifeOsLayoutClass.desktop);
      expect(LifeOsLayoutClass.fromWidth(1440).usesSidebarNavigation, isTrue);
    });
  });
}
