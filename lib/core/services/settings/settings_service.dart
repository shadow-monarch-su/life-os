import 'dart:convert';

import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../../database/app_database.dart';
import '../sync/sync_journal_service.dart';

/// Persistent offline application preferences stored in SQLite `app_settings`.
class LifeOsSettings {
  const LifeOsSettings({
    this.themeMode = ThemeMode.system,
    this.reduceTransparency = false,
    this.displayName = '',
    this.sidebarCollapsed = false,
    this.quietHoursEnabled = false,
    this.quietHoursStart = '22:00',
    this.quietHoursEnd = '07:00',
    this.trashRetentionDays = 180,
    this.moduleNotificationEnabled = const {
      'tasks': true,
      'goals': true,
      'habits': true,
      'content_studio': true,
      'deep_voice': true,
      'custom': true,
    },
  });

  final ThemeMode themeMode;
  final bool reduceTransparency;
  final String displayName;
  final bool sidebarCollapsed;
  final bool quietHoursEnabled;
  final String quietHoursStart; // HH:mm 24h
  final String quietHoursEnd; // HH:mm 24h
  final int trashRetentionDays;
  final Map<String, bool> moduleNotificationEnabled;

  String get effectiveGreetingName =>
      displayName.trim().isEmpty ? 'Workspace' : displayName.trim();

  LifeOsSettings copyWith({
    ThemeMode? themeMode,
    bool? reduceTransparency,
    String? displayName,
    bool? sidebarCollapsed,
    bool? quietHoursEnabled,
    String? quietHoursStart,
    String? quietHoursEnd,
    int? trashRetentionDays,
    Map<String, bool>? moduleNotificationEnabled,
  }) {
    return LifeOsSettings(
      themeMode: themeMode ?? this.themeMode,
      reduceTransparency: reduceTransparency ?? this.reduceTransparency,
      displayName: displayName ?? this.displayName,
      sidebarCollapsed: sidebarCollapsed ?? this.sidebarCollapsed,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietHoursStart: quietHoursStart ?? this.quietHoursStart,
      quietHoursEnd: quietHoursEnd ?? this.quietHoursEnd,
      trashRetentionDays: trashRetentionDays ?? this.trashRetentionDays,
      moduleNotificationEnabled:
          moduleNotificationEnabled ?? this.moduleNotificationEnabled,
    );
  }
}

/// Persists and streams [LifeOsSettings] from SQLite `app_settings` so every
/// preference survives app restarts, migrations, and encrypted backups.
class SettingsService {
  SettingsService(this._db, this._syncJournal);

  final AppDatabase _db;
  final SyncJournalService _syncJournal;

  static const String _kThemeMode = 'appearance.theme_mode';
  static const String _kReduceTransparency = 'appearance.reduce_transparency';
  static const String _kDisplayName = 'profile.display_name';
  static const String _kSidebarCollapsed = 'layout.sidebar_collapsed';
  static const String _kQuietHoursEnabled = 'notifications.quiet_hours_enabled';
  static const String _kQuietHoursStart = 'notifications.quiet_hours_start';
  static const String _kQuietHoursEnd = 'notifications.quiet_hours_end';
  static const String _kTrashRetentionDays = 'trash.retention_days';
  static const String _kModuleNotifications = 'notifications.module_prefs';

  Stream<LifeOsSettings> watchSettings() {
    return _db.select(_db.appSettings).watch().map(_fromRows);
  }

  Future<LifeOsSettings> loadSettings() async {
    final rows = await _db.select(_db.appSettings).get();
    return _fromRows(rows);
  }

  Future<void> setThemeMode(ThemeMode mode) =>
      _put(_kThemeMode, mode.name);

  Future<void> setReduceTransparency(bool enabled) =>
      _put(_kReduceTransparency, enabled);

  Future<void> setDisplayName(String name) =>
      _put(_kDisplayName, name.trim());

  Future<void> setSidebarCollapsed(bool collapsed) =>
      _put(_kSidebarCollapsed, collapsed);

  Future<void> setQuietHours({
    required bool enabled,
    String? start,
    String? end,
  }) async {
    await _put(_kQuietHoursEnabled, enabled);
    if (start != null) await _put(_kQuietHoursStart, start);
    if (end != null) await _put(_kQuietHoursEnd, end);
  }

  Future<void> setModuleNotificationEnabled(String module, bool enabled) async {
    final current = await loadSettings();
    final updated = Map<String, bool>.from(current.moduleNotificationEnabled)
      ..[module] = enabled;
    await _put(_kModuleNotifications, updated);
  }

  Future<void> _put(String key, Object value) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final encoded = jsonEncode(value);
    await _db.transaction(() async {
      await _db.into(_db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: key,
              valueJson: encoded,
              updatedAt: now,
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'app_settings',
        entityId: key,
        op: SyncOp.upsert,
        changedFields: {'key': key, 'value_json': encoded},
      );
    });
  }

  LifeOsSettings _fromRows(List<AppSetting> rows) {
    final map = <String, dynamic>{};
    for (final row in rows) {
      try {
        map[row.key] = jsonDecode(row.valueJson);
      } catch (_) {
        map[row.key] = row.valueJson;
      }
    }

    final rawTheme = map[_kThemeMode] as String?;
    final themeMode = switch (rawTheme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final defaults = const LifeOsSettings().moduleNotificationEnabled;
    final rawModPrefs = map[_kModuleNotifications];
    final modPrefs = Map<String, bool>.from(defaults);
    if (rawModPrefs is Map) {
      for (final entry in rawModPrefs.entries) {
        if (entry.value is bool) {
          modPrefs[entry.key.toString()] = entry.value as bool;
        }
      }
    }

    return LifeOsSettings(
      themeMode: themeMode,
      reduceTransparency: map[_kReduceTransparency] as bool? ?? false,
      displayName: map[_kDisplayName] as String? ?? '',
      sidebarCollapsed: map[_kSidebarCollapsed] as bool? ?? false,
      quietHoursEnabled: map[_kQuietHoursEnabled] as bool? ?? false,
      quietHoursStart: map[_kQuietHoursStart] as String? ?? '22:00',
      quietHoursEnd: map[_kQuietHoursEnd] as String? ?? '07:00',
      trashRetentionDays: map[_kTrashRetentionDays] as int? ?? 180,
      moduleNotificationEnabled: modPrefs,
    );
  }
}
