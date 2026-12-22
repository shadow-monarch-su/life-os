import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

/// Immutable UI appearance state shared across the entire application.
class AppearanceSettings {
  const AppearanceSettings({
    this.themeMode = ThemeMode.system,
    this.reduceTransparency = false,
  });

  final ThemeMode themeMode;
  final bool reduceTransparency;

  AppearanceSettings copyWith({
    ThemeMode? themeMode,
    bool? reduceTransparency,
  }) {
    return AppearanceSettings(
      themeMode: themeMode ?? this.themeMode,
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppearanceSettings &&
        other.themeMode == themeMode &&
        other.reduceTransparency == reduceTransparency;
  }

  @override
  int get hashCode => Object.hash(themeMode, reduceTransparency);
}

/// Riverpod 3.5 Notifier managing Light / Dark / System mode and Reduce
/// Transparency performance mode. Persistence to Drift `app_settings` will be
/// wired in Phase 4.
class AppearanceController extends Notifier<AppearanceSettings> {
  @override
  AppearanceSettings build() => const AppearanceSettings();

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
  }

  void toggleReduceTransparency() {
    state = state.copyWith(reduceTransparency: !state.reduceTransparency);
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceSettings>(
  AppearanceController.new,
);
