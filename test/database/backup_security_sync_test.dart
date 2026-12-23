import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/services/activity/activity_log_service.dart';
import 'package:life_os/core/services/attachments/attachment_service.dart';
import 'package:life_os/core/services/backup/backup_export_service.dart';
import 'package:life_os/core/services/relationships/entity_link_service.dart';
import 'package:life_os/core/services/search/global_search_service.dart';
import 'package:life_os/core/services/security/app_lock_service.dart';
import 'package:life_os/core/services/security/backup_crypto_engine.dart';
import 'package:life_os/core/services/sync/google_drive_sync_service.dart';
import 'package:life_os/core/services/sync/sync_journal_service.dart';
import 'package:life_os/core/services/tags/tags_service.dart';
import 'package:life_os/core/utils/local_date.dart';
import 'package:life_os/features/custom_sections/data/custom_section_repository.dart';
import 'package:life_os/features/goals/data/goal_repository.dart';
import 'package:life_os/features/habits/data/habit_repository.dart';
import 'package:life_os/features/notes/data/note_repository.dart';
import 'package:life_os/features/tasks/data/task_repository.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('BackupCryptoEngine — AES-256-GCM + Argon2id Dual-Password Security (SEC-01 & SEC-02)', () {
    final crypto = BackupCryptoEngine(kdfParams: KdfParams.fastTest);

    test(
        'Both Password A alone and Password B alone unlock identical DEK; wrong password & tampering fail; rotating Slot A preserves Slot B',
        () async {
      final secretPayload = Uint8List.fromList(
        utf8.encode('Life OS sensitive creator vault payload 2026'),
      );

      final envelope = await crypto.encrypt(
        plaintext: secretPayload,
        primaryPassword: 'Primary-Strong-Pass#1',
        secondaryPassword: 'Recovery-Strong-Pass#2',
        schemaVersion: 1,
      );

      // Plaintext & passwords must NEVER appear in serialized container
      final serializedText = utf8.decode(envelope.toBytes());
      expect(serializedText.contains('Primary-Strong-Pass#1'), isFalse);
      expect(serializedText.contains('Recovery-Strong-Pass#2'), isFalse);
      expect(serializedText.contains('creator vault payload'), isFalse);

      // Password A alone decrypts identically
      final parsed = EncryptedEnvelope.fromBytes(envelope.toBytes());
      final clearA = await crypto.decrypt(
        envelope: parsed,
        password: 'Primary-Strong-Pass#1',
      );
      expect(clearA, secretPayload);

      // Password B alone decrypts identically
      final clearB = await crypto.decrypt(
        envelope: parsed,
        password: 'Recovery-Strong-Pass#2',
      );
      expect(clearB, secretPayload);

      // Wrong password fails cleanly
      await expectLater(
        () => crypto.decrypt(envelope: parsed, password: 'WrongPassword!'),
        throwsA(isA<DecryptionException>()),
      );

      // Tampering with ciphertext fails GCM MAC verification cleanly
      final tamperedMap = parsed.toJson();
      final badCipher = base64Decode(tamperedMap['ciphertext_b64'] as String);
      badCipher[0] ^= 0xFF;
      tamperedMap['ciphertext_b64'] = base64Encode(badCipher);
      final tamperedEnv = EncryptedEnvelope.fromBytes(
        Uint8List.fromList(utf8.encode(jsonEncode(tamperedMap))),
      );
      await expectLater(
        () => crypto.decrypt(
          envelope: tamperedEnv,
          password: 'Primary-Strong-Pass#1',
        ),
        throwsA(isA<DecryptionException>()),
      );

      // Rotating Slot A leaves Slot B 100% intact!
      final rotated = await crypto.rotatePasswordSlot(
        envelope: parsed,
        currentUnlockPassword: 'Primary-Strong-Pass#1',
        targetSlotId: 'slot_a',
        newSlotPassword: 'Rotated-Primary-Pass#3',
      );
      await expectLater(
        () => crypto.decrypt(
          envelope: rotated,
          password: 'Primary-Strong-Pass#1',
        ),
        throwsA(isA<DecryptionException>()),
      );
      expect(
        await crypto.decrypt(
          envelope: rotated,
          password: 'Rotated-Primary-Pass#3',
        ),
        secretPayload,
      );
      expect(
        await crypto.decrypt(
          envelope: rotated,
          password: 'Recovery-Strong-Pass#2',
        ),
        secretPayload,
      );
    });
  });

  group('Full Encrypted Backup, Verified Restore, Corrupted Archive Protection & Exports (BKP-02 & BKP-05)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('life_os_phase8_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
        'Encrypted backup + restore preserves tasks, custom sections, notes, and attachments; corrupted restore aborts without modifying local DB',
        () async {
      final crypto = BackupCryptoEngine(kdfParams: KdfParams.fastTest);

      // Source DB with data + custom section + attachment
      final srcDb = AppDatabase(executor: NativeDatabase.memory());
      final srcSearch = GlobalSearchService(srcDb);
      final srcSync = SyncJournalService(srcDb);
      final srcActivity = ActivityLogService(srcDb);
      final srcLinks = EntityLinkService(srcDb, srcSync);
      final srcTags = TagsService(srcDb, srcSync, srcActivity);
      final srcAtt = AttachmentService(
        srcDb,
        srcSync,
        srcActivity,
        rootDirectoryProvider: () async => Directory('${tempDir.path}/src'),
      );
      final srcBackup = BackupExportService(
        srcDb,
        crypto,
        srcAtt,
        srcActivity,
        backupDirectoryProvider: () async => Directory('${tempDir.path}/src'),
      );
      final srcHabits = HabitRepository(srcDb, srcSearch, srcSync, srcActivity);
      final srcGoals = GoalRepository(srcDb, srcSearch, srcSync, srcActivity);
      final srcTasks = TaskRepository(
        srcDb,
        srcSearch,
        srcSync,
        srcActivity,
        srcHabits,
        srcGoals,
      );
      final srcNotes = NoteRepository(
        srcDb,
        srcSearch,
        srcTags,
        srcLinks,
        srcSync,
        srcActivity,
      );
      final srcCustom = CustomSectionRepository(
        srcDb,
        srcSearch,
        srcLinks,
        srcSync,
        srcActivity,
      );

      await srcTasks.createManualTask(
        title: 'Finalize Thumbnail',
        dueDate: const LocalDate(2026, 12, 22),
      );
      final note = await srcNotes.createNote(
        title: 'Episode Hook',
        bodyMarkdown: 'Open with the benchmark.',
      );
      final section = await srcCustom.createSection(name: 'Equipment');
      await srcCustom.createRecord(
        sectionId: section.id,
        primaryTitle: 'Sony FX3',
      );
      await srcAtt.saveBytes(
        entityType: 'note',
        entityId: note.id,
        fileName: 'outline.md',
        bytes: utf8.encode('# Outline\n1. Hook\n2. Demo'),
      );

      // Test Readable JSON & Per-Section CSV exports
      final jsonFile = await srcBackup.exportReadableJsonFile();
      expect(await jsonFile.exists(), isTrue);
      final csv = await srcBackup.exportSectionCsv('task_instances');
      expect(csv, contains('Finalize Thumbnail'));

      // Create dual-password encrypted backup
      final artifact = await srcBackup.createEncryptedBackup(
        primaryPassword: 'Vault-Primary-2026',
        secondaryPassword: 'Vault-Backup-2026',
      );
      final backupBytes = await File(artifact.filePath).readAsBytes();
      expect(artifact.attachmentCount, 1);

      // Fresh Target DB (simulating new Android/Windows device)
      final dstDb = AppDatabase(executor: NativeDatabase.memory());
      final dstSync = SyncJournalService(dstDb);
      final dstActivity = ActivityLogService(dstDb);
      final dstAtt = AttachmentService(
        dstDb,
        dstSync,
        dstActivity,
        rootDirectoryProvider: () async => Directory('${tempDir.path}/dst'),
      );
      final dstBackup = BackupExportService(
        dstDb,
        crypto,
        dstAtt,
        dstActivity,
        backupDirectoryProvider: () async => Directory('${tempDir.path}/dst'),
      );

      // Add a pre-existing row in target DB and try restoring a CORRUPTED archive
      await dstDb.into(dstDb.goals).insert(
            GoalsCompanion.insert(
              id: 'existing_local_goal',
              name: 'Do Not Wipe On Corrupt Restore',
              startDate: '2026-12-22',
              createdAt: '2026-12-22T00:00:00Z',
              updatedAt: '2026-12-22T00:00:00Z',
            ),
          );
      final corruptBytes = Uint8List.fromList(backupBytes);
      corruptBytes[corruptBytes.length ~/ 2] ^= 0x55;

      await expectLater(
        () => dstBackup.restoreEncryptedBackup(
          encryptedBytes: corruptBytes,
          password: 'Vault-Backup-2026',
        ),
        throwsA(anything),
      );
      // Local data MUST remain untouched when restore verification fails!
      final stillThere = await dstDb.select(dstDb.goals).get();
      expect(stillThere.single.id, 'existing_local_goal');

      // Now restore genuine encrypted backup using SECONDARY password alone!
      final restoreRes = await dstBackup.restoreEncryptedBackup(
        encryptedBytes: backupBytes,
        password: 'Vault-Backup-2026',
      );
      expect(restoreRes.restoredRows, greaterThan(0));
      expect(restoreRes.restoredAttachments, 1);
      expect(restoreRes.preRestoreBackupPath, isNotNull);

      final restoredTasks = await dstDb.select(dstDb.taskInstances).get();
      expect(restoredTasks.any((t) => t.title == 'Finalize Thumbnail'), isTrue);
      final restoredCustom = await dstDb.select(dstDb.customRecords).get();
      expect(restoredCustom.any((r) => r.primaryTitle == 'Sony FX3'), isTrue);
      final restoredAttachments = await dstAtt.listAllActive();
      expect(restoredAttachments.length, 1);
      expect(await (await dstAtt.resolveFile(restoredAttachments.single)).exists(), isTrue);

      await srcDb.close();
      await dstDb.close();
    });
  });

  group('Incremental Encrypted Drive Sync, Conflicts & App Lock (BKP-01, BKP-03, BKP-04, SEC-03)', () {
    test(
        'Two devices sync encrypted deltas through Life OS/Sync/ and preserve concurrent edits as explicit sync_conflicts',
        () async {
      final crypto = BackupCryptoEngine(kdfParams: KdfParams.fastTest);
      final drive = InMemoryDriveTransport();

      final devA = AppDatabase(executor: NativeDatabase.memory());
      final devB = AppDatabase(executor: NativeDatabase.memory());
      final syncJournalA = SyncJournalService(devA);
      final syncJournalB = SyncJournalService(devB);
      final syncA = IncrementalSyncService(devA, syncJournalA, crypto);
      final syncB = IncrementalSyncService(devB, syncJournalB, crypto);

      // Device A edits note_1 offline and syncs encrypted delta
      await syncJournalA.recordMutation(
        tableName: 'notes',
        entityId: 'note_shared_1',
        op: SyncOp.upsert,
        changedFields: {'title': 'Title from Android'},
      );
      final runA = await syncA.syncNow(
        transport: drive,
        syncPassword: 'Sync-Key-Strong-2026',
      );
      expect(runA.uploadedChanges, 1);
      expect(
        drive.createdFolders,
        containsAll([
          'Life OS',
          'Life OS/Backups',
          'Life OS/Sync',
          'Life OS/Attachments',
        ]),
      );

      // Device B concurrently edits note_shared_1 offline before syncing
      await syncJournalB.recordMutation(
        tableName: 'notes',
        entityId: 'note_shared_1',
        op: SyncOp.upsert,
        changedFields: {'title': 'Title from Windows'},
      );
      final runB = await syncB.syncNow(
        transport: drive,
        syncPassword: 'Sync-Key-Strong-2026',
      );
      expect(runB.uploadedChanges, 1);
      expect(runB.conflictsDetected, 1);

      final conflicts = await syncB.watchOpenConflicts().first;
      expect(conflicts.length, 1);
      expect(conflicts.single.entityId, 'note_shared_1');
      await syncB.resolveConflict(
        conflictId: conflicts.single.id,
        strategy: 'keep_local',
      );
      expect(await syncB.watchOpenConflicts().first, isEmpty);

      // App Lock uses salted Argon2id verifier (never stores plaintext)
      final lockService = AppLockService(devA, crypto);
      expect(await lockService.isLockEnabled(), isFalse);
      await lockService.enableAppLock(pinOrPassword: '482910');
      expect(await lockService.isLockEnabled(), isTrue);
      expect(await lockService.verifyUnlock('482910'), isTrue);
      expect(await lockService.verifyUnlock('000000'), isFalse);

      final rawSettings = await devA.select(devA.appSettings).get();
      expect(rawSettings.any((s) => s.valueJson.contains('482910')), isFalse);

      await devA.close();
      await devB.close();
    });
  });
}
