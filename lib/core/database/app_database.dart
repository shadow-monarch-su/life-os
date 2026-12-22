import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/id_generator.dart';
import 'database_backup_helper.dart';
import 'tables/creator_tables.dart';
import 'tables/custom_section_tables.dart';
import 'tables/personal_tables.dart';
import 'tables/productivity_tables.dart';
import 'tables/shared_service_tables.dart';
import 'tables/sync_backup_tables.dart';
import 'tables/system_tables.dart';

part 'app_database.g.dart';

/// Optional hook invoked right before executing schema upgrades to create a
/// local safety backup on disk.
typedef PreMigrationBackupCallback = Future<void> Function(
  int fromVersion,
  int toVersion,
);

/// Central offline-first SQLite database for Life OS powered by Drift 2.36.
///
/// Includes specialized relational tables for all built-in modules alongside
/// day-one tables for the Custom No-Code Section Builder, Universal
/// Relationships, Tags, Activity History, 6-Month Trash, Offline Notification
/// Center, FTS5 Global Search, and Incremental Sync Journal.
@DriftDatabase(
  tables: [
    // System & shell
    AppSettings,
    DeviceIdentities,
    DashboardWidgets,
    NavigationPins,
    // Productivity
    DayActivations,
    TaskTemplates,
    TaskInstances,
    TaskSubtasks,
    TaskPostponements,
    FocusSessions,
    Goals,
    GoalMilestones,
    GoalMeasurements,
    Habits,
    HabitLogs,
    Notes,
    // Creator
    Channels,
    ContentPipelineStages,
    ContentTitles,
    ContentScripts,
    Prompts,
    PromptVersions,
    // Personal
    WatchlistCategories,
    WatchlistItems,
    WatchlistSeasons,
    VoiceGoals,
    VoiceExercises,
    VoiceSessionItems,
    VoiceMeasurements,
    // Day-one Custom No-Code Section Builder
    CustomSections,
    CustomFields,
    CustomRecords,
    CustomViews,
    // Day-one Global Shared Services
    Tags,
    EntityTags,
    EntityLinks,
    Attachments,
    ActivityLogs,
    AppNotifications,
    Templates,
    AutomationRules,
    AutomationRuns,
    // Day-one Sync & Backup Infrastructure
    SyncJournalEntries,
    SyncPeers,
    SyncConflicts,
    BackupHistories,
  ],
  include: {'tables/search_index.drift'},
)
class AppDatabase extends _$AppDatabase {
  AppDatabase({
    QueryExecutor? executor,
    this.safetyBackupDirectory,
    this.onBeforeMigrationBackup,
  }) : super(executor ?? _openDefaultConnection());

  /// Current schema version. Every bump MUST export a Drift schema snapshot
  /// (`dart run drift_dev schema dump`) and add a non-destructive step migration
  /// covered by automated migration tests.
  static const int currentSchemaVersion = 1;

  /// Optional directory for automatic pre-migration safety backups.
  final Directory? safetyBackupDirectory;

  /// Optional callback invoked before non-destructive migrations run.
  final PreMigrationBackupCallback? onBeforeMigrationBackup;

  @override
  int get schemaVersion => currentSchemaVersion;

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(
      name: 'life_os',
      native: const DriftNativeOptions(
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );
  }

  /// Resolves the default directory where local safety backups are stored.
  static Future<Directory> resolveDefaultBackupDirectory() async {
    final supportDir = await getApplicationSupportDirectory();
    final dir = Directory(p.join(supportDir.path, 'safety_backups'));
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await _seedBuiltInDefaults();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // 1. Always create a verified local safety backup before migrating.
        if (onBeforeMigrationBackup != null) {
          await onBeforeMigrationBackup!(from, to);
        } else if (safetyBackupDirectory != null) {
          await createPreMigrationSafetyBackup(
            fromVersion: from,
            toVersion: to,
            directory: safetyBackupDirectory!,
          );
        }

        // 2. Disable foreign keys outside transaction, run atomic non-destructive
        //    step migrations, verify FK integrity, then re-enable foreign keys.
        await customStatement('PRAGMA foreign_keys = OFF;');
        try {
          await transaction(() async {
            await runNonDestructiveUpgradeSteps(m, from, to);
          });

          final fkViolations =
              await customSelect('PRAGMA foreign_key_check;').get();
          if (fkViolations.isNotEmpty) {
            throw StateError(
              'Foreign key integrity check failed after migration '
              'v$from -> v$to: ${fkViolations.map((r) => r.data).toList()}',
            );
          }
        } finally {
          await customStatement('PRAGMA foreign_keys = ON;');
        }
      },
      beforeOpen: (OpeningDetails details) async {
        await customStatement('PRAGMA foreign_keys = ON;');
        await customStatement('PRAGMA busy_timeout = 5000;');
        // Enable Write-Ahead Logging for crash-safe concurrent reads on disk DBs.
        // In-memory SQLite returns 'memory' safely without failing.
        await customStatement('PRAGMA journal_mode = WAL;');
      },
    );
  }

  /// Non-destructive incremental upgrade router.
  ///
  /// Rule: NEVER drop user tables or silently discard user rows. Each future
  /// schema bump (`from < 2`, etc.) appends an additive/transformative step
  /// backed by exported `drift_schemas/` and `SchemaVerifier` tests.
  @protected
  Future<void> runNonDestructiveUpgradeSteps(
    Migrator m,
    int from,
    int to,
  ) async {
    // Schema v1 is the initial production schema baseline.
    // Future migrations will be added incrementally here (e.g. via stepByStep).
  }

  /// Creates an atomic, verified pre-migration SQLite snapshot and records it
  /// in `backup_histories`.
  Future<LocalSafetyBackupResult> createPreMigrationSafetyBackup({
    required int fromVersion,
    required int toVersion,
    required Directory directory,
  }) async {
    final result = await DatabaseBackupHelper.createSafetySnapshot(
      database: this,
      backupDirectory: directory,
      prefix: 'safety_pre_migration_v${fromVersion}_to_v$toVersion',
    );
    await into(backupHistories).insert(
      BackupHistoriesCompanion.insert(
        id: IdGenerator.nextId(),
        backupType: 'pre_migration',
        location: 'local',
        fileName: result.fileName,
        formatVersion: const Value(1),
        byteSize: Value(result.byteSize),
        sha256: Value(result.sha256Hex),
        createdAt: DateTime.now().toUtc().toIso8601String(),
        verifiedAt: Value(DateTime.now().toUtc().toIso8601String()),
      ),
    );
    return result;
  }

  /// Seeds strictly non-personal system reference data on first creation:
  /// - Local device identity
  /// - Default configurable Content Studio pipeline stages
  /// - Built-in Watchlist categories
  /// - Default Command Center dashboard widget configuration
  ///
  /// Never inserts fake personal tasks, notes, channels, or placeholder items.
  Future<void> _seedBuiltInDefaults() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = IdGenerator.nextDeviceId();

    await into(deviceIdentities).insert(
      DeviceIdentitiesCompanion.insert(
        deviceId: deviceId,
        deviceName: _defaultDeviceName(),
        platform: Platform.operatingSystem,
        createdAt: now,
      ),
      mode: InsertMode.insertOrIgnore,
    );

    // Default Content Studio pipeline (Section 5E)
    const pipelineDefs = [
      ('idea', 'Idea', false),
      ('title', 'Title', false),
      ('script', 'Script', false),
      ('recording', 'Recording', false),
      ('editing', 'Editing', false),
      ('thumbnail', 'Thumbnail', false),
      ('ready_to_publish', 'Ready to Publish', false),
      ('published', 'Published', true),
    ];
    await batch((b) {
      for (var i = 0; i < pipelineDefs.length; i++) {
        final (key, name, isTerminal) = pipelineDefs[i];
        b.insert(
          contentPipelineStages,
          ContentPipelineStagesCompanion.insert(
            id: 'stage_$key',
            name: name,
            stageKey: key,
            sortOrder: Value(i),
            isTerminalPublished: Value(isTerminal),
            isBuiltIn: const Value(true),
            createdAt: now,
            updatedAt: now,
            lastModifiedBy: Value(deviceId),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });

    // Built-in Watchlist categories (Section 5H — user can add custom ones too)
    const watchlistDefs = [
      ('anime', 'Anime', true),
      ('movies', 'Movies', false),
      ('web_series', 'Web Series', true),
      ('kdrama', 'K-Dramas', true),
      ('websites', 'Websites', false),
    ];
    await batch((b) {
      for (var i = 0; i < watchlistDefs.length; i++) {
        final (slug, name, episodic) = watchlistDefs[i];
        b.insert(
          watchlistCategories,
          WatchlistCategoriesCompanion.insert(
            id: 'watchlist_cat_$slug',
            name: name,
            isEpisodic: Value(episodic),
            isBuiltIn: const Value(true),
            sortOrder: Value(i),
            createdAt: now,
            updatedAt: now,
            lastModifiedBy: Value(deviceId),
          ),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });

    // Default customizable Dashboard widget layout (Section 5A)
    await seedDefaultDashboardLayout(now: now, deviceId: deviceId);
  }

  /// Inserts or restores the default Command Center Dashboard widget layout.
  Future<void> seedDefaultDashboardLayout({
    String? now,
    String? deviceId,
  }) async {
    final ts = now ?? DateTime.now().toUtc().toIso8601String();
    final actor = deviceId ?? await getOrCreateDeviceId();

    const defaults = [
      ('widget_shortcuts', 'quick_shortcuts', 'Quick Shortcuts', 0, 2, 1),
      ('widget_today', 'today_tasks', 'Today', 1, 2, 1),
      ('widget_goals', 'goals_summary', 'Goals', 2, 1, 1),
      ('widget_habits', 'habits_summary', 'Habits', 3, 1, 1),
      ('widget_focus', 'focus_session', 'Focus Session', 4, 2, 1),
      ('widget_studio', 'content_overview', 'Content Studio', 5, 2, 1),
      ('widget_notes', 'recent_notes', 'Quick Notes', 6, 1, 1),
      ('widget_reminders', 'important_reminders', 'Reminders', 7, 1, 1),
    ];

    await batch((b) {
      for (final (id, type, title, order, colSpan, rowSpan) in defaults) {
        b.insert(
          dashboardWidgets,
          DashboardWidgetsCompanion.insert(
            id: id,
            widgetType: type,
            title: title,
            gridOrder: Value(order),
            colSpan: Value(colSpan),
            rowSpan: Value(rowSpan),
            isVisible: const Value(true),
            createdAt: ts,
            updatedAt: ts,
            lastModifiedBy: Value(actor),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  /// Returns the persistent device UUID for this installation.
  Future<String> getOrCreateDeviceId() async {
    final existing = await select(deviceIdentities).get();
    if (existing.isNotEmpty) return existing.first.deviceId;
    final id = IdGenerator.nextDeviceId();
    final now = DateTime.now().toUtc().toIso8601String();
    await into(deviceIdentities).insert(
      DeviceIdentitiesCompanion.insert(
        deviceId: id,
        deviceName: _defaultDeviceName(),
        platform: Platform.operatingSystem,
        createdAt: now,
      ),
    );
    return id;
  }

  static String _defaultDeviceName() {
    try {
      final host = Platform.localHostname;
      if (host.isNotEmpty) return host;
    } catch (_) {
      // Fallback safely on sandboxed mobile platforms.
    }
    return 'Life OS (${Platform.operatingSystem})';
  }

  /// Quick SQLite diagnostics for Settings -> Database Health.
  Future<DatabaseHealthSnapshot> inspectHealth() async {
    final integrityRows = await customSelect('PRAGMA integrity_check;').get();
    final journalRows = await customSelect('PRAGMA journal_mode;').get();
    final fkRows = await customSelect('PRAGMA foreign_keys;').get();
    final pendingSync = await (select(syncJournalEntries)
          ..where((t) => t.uploadedAt.isNull()))
        .get();
    final backups = await select(backupHistories).get();

    return DatabaseHealthSnapshot(
      schemaVersion: schemaVersion,
      integrityOk: integrityRows.isNotEmpty &&
          integrityRows.first.data.values.first?.toString().toLowerCase() ==
              'ok',
      journalMode: journalRows.isNotEmpty
          ? journalRows.first.data.values.first?.toString() ?? 'unknown'
          : 'unknown',
      foreignKeysEnabled: fkRows.isNotEmpty &&
          fkRows.first.data.values.first?.toString() == '1',
      pendingSyncEntries: pendingSync.length,
      recordedBackups: backups.length,
    );
  }
}

/// Offline diagnostic snapshot surfaced in Settings -> Storage & Integrity.
class DatabaseHealthSnapshot {
  const DatabaseHealthSnapshot({
    required this.schemaVersion,
    required this.integrityOk,
    required this.journalMode,
    required this.foreignKeysEnabled,
    required this.pendingSyncEntries,
    required this.recordedBackups,
  });

  final int schemaVersion;
  final bool integrityOk;
  final String journalMode;
  final bool foreignKeysEnabled;
  final int pendingSyncEntries;
  final int recordedBackups;
}
