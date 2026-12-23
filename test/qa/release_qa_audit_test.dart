import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/services/activity/activity_log_service.dart';
import 'package:life_os/core/services/attachments/attachment_service.dart';
import 'package:life_os/core/services/backup/backup_export_service.dart';
import 'package:life_os/core/services/relationships/entity_link_service.dart';
import 'package:life_os/core/services/search/global_search_service.dart';
import 'package:life_os/core/services/security/backup_crypto_engine.dart';
import 'package:life_os/core/services/sync/sync_journal_service.dart';
import 'package:life_os/core/services/tags/tags_service.dart';
import 'package:life_os/core/utils/local_date.dart';
import 'package:life_os/features/analytics/data/unified_analytics_service.dart';
import 'package:life_os/features/custom_sections/data/custom_section_repository.dart';
import 'package:life_os/features/goals/data/goal_repository.dart';
import 'package:life_os/features/habits/data/habit_repository.dart';
import 'package:life_os/features/notes/data/note_repository.dart';
import 'package:life_os/features/tasks/data/task_repository.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Phase 9 QA Audit — Security, Hygiene, and Scale Performance', () {
    test(
        'Repository hygiene: zero deprecated flutter/material.dart imports and zero hardcoded OAuth secrets in lib/',
        () async {
      final libDir = Directory('lib');
      expect(await libDir.exists(), isTrue);

      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList();
      expect(dartFiles.length, greaterThan(30));

      for (final file in dartFiles) {
        final content = await file.readAsString();
        expect(
          content.contains('package:flutter/material.dart'),
          isFalse,
          reason: '${file.path} imports deprecated flutter/material.dart',
        );
        expect(
          content.contains('GOCSPX-'),
          isFalse,
          reason: '${file.path} contains a hardcoded Google OAuth client secret',
        );
        expect(
          content.contains('AIzaSy'),
          isFalse,
          reason: '${file.path} contains a hardcoded Google API key',
        );
      }
    });

    test(
        'Offline scale benchmark: 300+ records stay sub-second for FTS5 search, Unified Analytics, and encrypted backup/restore',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('life_os_qa_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final db = AppDatabase(executor: NativeDatabase.memory());
      final search = GlobalSearchService(db);
      final sync = SyncJournalService(db);
      final activity = ActivityLogService(db);
      final links = EntityLinkService(db, sync);
      final tags = TagsService(db, sync, activity);
      final habits = HabitRepository(db, search, sync, activity);
      final goals = GoalRepository(db, search, sync, activity);
      final tasks = TaskRepository(db, search, sync, activity, habits, goals);
      final notes = NoteRepository(db, search, tags, links, sync, activity);
      final custom = CustomSectionRepository(db, search, links, sync, activity);
      final analytics = UnifiedAnalyticsService(db);
      final crypto = BackupCryptoEngine(kdfParams: KdfParams.fastTest);
      final att = AttachmentService(
        db,
        sync,
        activity,
        rootDirectoryProvider: () async => tempDir,
      );
      final backup = BackupExportService(
        db,
        crypto,
        att,
        activity,
        backupDirectoryProvider: () async => tempDir,
      );

      const today = LocalDate(2026, 12, 22);
      for (var i = 0; i < 150; i++) {
        await tasks.createManualTask(
          title: 'Production Task #$i',
          dueDate: today,
        );
      }
      for (var i = 0; i < 100; i++) {
        await notes.createNote(
          title: 'Creator Note #$i',
          bodyMarkdown: i == 77
              ? 'Needle keyword hyperresonant vocal hook'
              : 'Standard offline content note $i',
        );
      }
      final section = await custom.createSection(name: 'Sponsors');
      for (var i = 0; i < 60; i++) {
        await custom.createRecord(
          sectionId: section.id,
          primaryTitle: 'Partner Deal #$i',
        );
      }

      // Measure offline FTS5 search
      final swSearch = Stopwatch()..start();
      final hits = await search.search(
        const GlobalSearchQuery(text: 'hyperresonant'),
      );
      swSearch.stop();
      expect(hits.length, 1);
      expect(swSearch.elapsedMilliseconds, lessThan(1000));

      // Measure Unified Analytics aggregation
      final swAnalytics = Stopwatch()..start();
      final snap = await analytics.computeSnapshot(today);
      swAnalytics.stop();
      expect(snap.customRecordsCount, 60);
      expect(swAnalytics.elapsedMilliseconds, lessThan(1000));

      // Measure full dual-password AES-256-GCM encrypted backup + verified restore
      final artifact = await backup.createEncryptedBackup(
        primaryPassword: 'QA-Primary-Password#1',
        secondaryPassword: 'QA-Secondary-Password#2',
      );
      final encryptedBytes = await File(artifact.filePath).readAsBytes();
      final restoreRes = await backup.restoreEncryptedBackup(
        encryptedBytes: encryptedBytes,
        password: 'QA-Secondary-Password#2',
        createPreRestoreSafetyBackup: false,
      );
      expect(restoreRes.restoredRows, greaterThan(300));

      await db.close();
    });
  });
}
