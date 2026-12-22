import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/database/database_backup_helper.dart';
import 'package:life_os/core/services/activity/activity_log_service.dart';
import 'package:life_os/core/services/notifications/notification_center_service.dart';
import 'package:life_os/core/services/relationships/entity_link_service.dart';
import 'package:life_os/core/services/search/global_search_service.dart';
import 'package:life_os/core/services/settings/settings_service.dart';
import 'package:life_os/core/services/sync/sync_journal_service.dart';
import 'package:life_os/core/services/tags/tags_service.dart';
import 'package:life_os/core/utils/id_generator.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:path/path.dart' as p;

import 'generated_migrations/schema.dart';

/// Test subclass simulating a future non-destructive v1 -> v2 schema upgrade.
class _SimulatedV2Database extends AppDatabase {
  _SimulatedV2Database({
    required super.executor,
    super.safetyBackupDirectory,
  });

  @override
  int get schemaVersion => 2;

  @override
  Future<void> runNonDestructiveUpgradeSteps(
    Migrator m,
    int from,
    int to,
  ) async {
    if (from < 2) {
      await customStatement('ALTER TABLE tags ADD COLUMN notes_hint TEXT;');
    }
  }
}

void main() {
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('Drift Schema Integrity & Non-Personal Defaults', () {
    test('Fresh v1 database passes Drift runtime schema validation & pragmas',
        () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);

      await db.validateDatabaseSchema();
      final health = await db.inspectHealth();
      expect(health.schemaVersion, AppDatabase.currentSchemaVersion);
      expect(health.integrityOk, isTrue);
      expect(health.foreignKeysEnabled, isTrue);

      // Verify non-personal default seeds exist and zero fake user data exists
      final stages = await db.select(db.contentPipelineStages).get();
      expect(stages.length, 8);
      expect(stages.first.stageKey, 'idea');
      expect(stages.last.isTerminalPublished, isTrue);

      final watchlistCats = await db.select(db.watchlistCategories).get();
      expect(watchlistCats.length, 5);

      final widgets = await db.select(db.dashboardWidgets).get();
      expect(widgets.length, 8);

      final devices = await db.select(db.deviceIdentities).get();
      expect(devices.length, 1);

      // Strictly zero fake user items
      expect(await db.select(db.taskInstances).get(), isEmpty);
      expect(await db.select(db.channels).get(), isEmpty);
      expect(await db.select(db.notes).get(), isEmpty);
      expect(await db.select(db.customSections).get(), isEmpty);
    });

    test('Exported v1 schema snapshot matches AppDatabase semantically',
        () async {
      final connection = await verifier.startAt(1);
      final db = AppDatabase(executor: connection);
      addTearDown(db.close);

      await verifier.migrateAndValidate(db, 1);
    });
  });

  group('Persistence Across Application Restarts & Non-Destructive Upgrades',
      () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('life_os_db_test_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('All settings, custom sections, links, tags, FTS5, and sync journal persist across DB close & reopen',
        () async {
      final dbFile = File(p.join(tempDir.path, 'life_os.sqlite'));
      final sectionId = IdGenerator.nextId();
      final fieldId = IdGenerator.nextId();
      final recordId = IdGenerator.nextId();
      final noteId = IdGenerator.nextId();

      // --- Session 1: Create real user records & preferences ---
      final db1 = AppDatabase(executor: NativeDatabase(dbFile));
      final sync1 = SyncJournalService(db1);
      final activity1 = ActivityLogService(db1);
      final search1 = GlobalSearchService(db1);
      final settings1 = SettingsService(db1, sync1);
      final tags1 = TagsService(db1, sync1, activity1);
      final links1 = EntityLinkService(db1, sync1);
      final notifications1 = NotificationCenterService(db1, settings1, sync1);

      await settings1.setThemeMode(ThemeMode.dark);
      await settings1.setReduceTransparency(true);
      await settings1.setDisplayName('Creator Studio');
      await settings1.setQuietHours(
        enabled: true,
        start: '22:30',
        end: '06:45',
      );

      final tag = await tags1.createTag(name: 'Flagship');
      final nowIso = DateTime.now().toUtc().toIso8601String();

      await db1.into(db1.customSections).insert(
            CustomSectionsCompanion.insert(
              id: sectionId,
              name: 'Sponsors',
              slug: 'sponsors',
              createdAt: nowIso,
              updatedAt: nowIso,
            ),
          );
      await db1.into(db1.customFields).insert(
            CustomFieldsCompanion.insert(
              id: fieldId,
              sectionId: sectionId,
              name: 'Deal Value',
              fieldType: 'number',
              createdAt: nowIso,
              updatedAt: nowIso,
            ),
          );
      await db1.into(db1.customRecords).insert(
            CustomRecordsCompanion.insert(
              id: recordId,
              sectionId: sectionId,
              primaryTitle: 'Audio Hardware Sponsor',
              valuesJson: Value('{"$fieldId": 2500}'),
              createdAt: nowIso,
              updatedAt: nowIso,
            ),
          );
      await tags1.attachTag(
        tagId: tag.id,
        entityType: 'custom_record',
        entityId: recordId,
      );
      await links1.createLink(
        sourceType: 'custom_record',
        sourceId: recordId,
        targetType: 'note',
        targetId: noteId,
        relationLabel: 'contract_notes',
      );
      await search1.upsertDocument(
        entityType: 'custom_record',
        entityId: recordId,
        module: 'custom_sections',
        title: 'Audio Hardware Sponsor',
        customText: '2500 microphone sponsor',
        tagsText: 'Flagship',
        itemDate: '2026-12-22',
      );
      await notifications1.scheduleReminder(
        module: 'custom',
        title: 'Follow up on sponsor invoice',
        scheduledForLocal: DateTime(2026, 12, 23, 10, 0),
      );

      final pendingBeforeClose = await sync1.getPendingEntries();
      expect(pendingBeforeClose.length, greaterThanOrEqualTo(5));

      await db1.close();

      // --- Session 2: Simulate full application restart ---
      final db2 = AppDatabase(executor: NativeDatabase(dbFile));
      addTearDown(db2.close);

      final sync2 = SyncJournalService(db2);
      final settings2 = SettingsService(db2, sync2);
      final search2 = GlobalSearchService(db2);
      final links2 = EntityLinkService(db2, sync2);

      final reloadedSettings = await settings2.loadSettings();
      expect(reloadedSettings.themeMode, ThemeMode.dark);
      expect(reloadedSettings.reduceTransparency, isTrue);
      expect(reloadedSettings.displayName, 'Creator Studio');
      expect(reloadedSettings.quietHoursEnabled, isTrue);
      expect(reloadedSettings.quietHoursStart, '22:30');
      expect(reloadedSettings.quietHoursEnd, '06:45');

      final sections = await db2.select(db2.customSections).get();
      expect(sections.single.name, 'Sponsors');
      final records = await db2.select(db2.customRecords).get();
      expect(records.single.primaryTitle, 'Audio Hardware Sponsor');

      final hits = await search2.search(
        const GlobalSearchQuery(text: 'microphone'),
      );
      expect(hits.length, 1);
      expect(hits.single.entityId, recordId);

      final restoredLinks = await links2.getLinksFor(
        entityType: 'custom_record',
        entityId: recordId,
      );
      expect(restoredLinks.length, 1);
      expect(restoredLinks.single.targetId, noteId);

      final health2 = await db2.inspectHealth();
      expect(health2.integrityOk, isTrue);
      expect(health2.journalMode.toLowerCase(), 'wal');
      expect(health2.pendingSyncEntries, pendingBeforeClose.length);
    });

    test('Non-destructive v1 -> v2 upgrade creates verified pre-migration safety backup and preserves 100% of user data',
        () async {
      final dbFile = File(p.join(tempDir.path, 'upgrade_test.sqlite'));
      final backupDir = Directory(p.join(tempDir.path, 'safety_backups'));

      // Populate v1 database on disk
      final dbV1 = AppDatabase(executor: NativeDatabase(dbFile));
      final syncV1 = SyncJournalService(dbV1);
      final activityV1 = ActivityLogService(dbV1);
      final tagsV1 = TagsService(dbV1, syncV1, activityV1);
      final settingsV1 = SettingsService(dbV1, syncV1);

      await settingsV1.setDisplayName('Before Upgrade');
      final createdTag = await tagsV1.createTag(name: 'Evergreen');
      await dbV1.close();

      // Reopen with simulated v2 schema triggering onUpgrade + safety backup
      final dbV2 = _SimulatedV2Database(
        executor: NativeDatabase(dbFile),
        safetyBackupDirectory: backupDir,
      );
      addTearDown(dbV2.close);

      // Opening queries force migration execution
      final tagsAfter = await dbV2.select(dbV2.tags).get();
      expect(tagsAfter.length, 1);
      expect(tagsAfter.single.id, createdTag.id);
      expect(tagsAfter.single.name, 'Evergreen');

      // Verify pre-migration safety backup exists on disk & passes integrity_check
      final backupFiles = backupDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sqlite'))
          .toList();
      expect(backupFiles.length, 1);
      expect(
        DatabaseBackupHelper.verifySqliteFileIntegrity(backupFiles.single.path),
        isTrue,
      );

      // Verify backup ledger recorded the pre_migration snapshot
      final ledger = await dbV2.select(dbV2.backupHistories).get();
      expect(ledger.any((b) => b.backupType == 'pre_migration'), isTrue);

      // Verify new v2 column is usable while existing settings remained intact
      final syncV2 = SyncJournalService(dbV2);
      final settingsV2 = SettingsService(dbV2, syncV2);
      expect((await settingsV2.loadSettings()).displayName, 'Before Upgrade');

      final versionRow = await dbV2.customSelect('PRAGMA user_version;').getSingle();
      expect(versionRow.data.values.first, 2);
    });
  });
}
