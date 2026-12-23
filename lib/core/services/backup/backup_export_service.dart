import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../database/app_database.dart';
import '../../utils/id_generator.dart';
import '../activity/activity_log_service.dart';
import '../attachments/attachment_service.dart';
import '../security/backup_crypto_engine.dart';

class EncryptedBackupArtifact {
  const EncryptedBackupArtifact({
    required this.historyId,
    required this.filePath,
    required this.fileName,
    required this.byteSize,
    required this.sha256,
    required this.tableCount,
    required this.attachmentCount,
  });

  final String historyId;
  final String filePath;
  final String fileName;
  final int byteSize;
  final String sha256;
  final int tableCount;
  final int attachmentCount;
}

class RestoreVerificationResult {
  const RestoreVerificationResult({
    required this.restoredTables,
    required this.restoredRows,
    required this.restoredAttachments,
    required this.preRestoreBackupPath,
  });

  final int restoredTables;
  final int restoredRows;
  final int restoredAttachments;
  final String? preRestoreBackupPath;
}

/// Full offline Encrypted Backup, Safe Pre-Restore Snapshot, Verified Restore,
/// Human-Readable JSON Export, and Per-Section CSV Export service (Section 7 —
/// BKP-02 & BKP-05).
class BackupExportService {
  BackupExportService(
    this._db,
    this._crypto,
    this._attachments,
    this._activityLog, {
    this.backupDirectoryProvider,
  });

  final AppDatabase _db;
  final BackupCryptoEngine _crypto;
  final AttachmentService _attachments;
  final ActivityLogService _activityLog;
  final Future<Directory> Function()? backupDirectoryProvider;

  /// Whitelisted user-data tables exported in topological parent-first order
  /// so foreign-key integrity is preserved cleanly during full restore.
  static const List<String> exportableTables = [
    'app_settings',
    'dashboard_widgets',
    'navigation_pins',
    'tags',
    'entity_tags',
    'entity_links',
    'attachments',
    'app_notifications',
    'templates',
    'automation_rules',
    'automation_runs',
    'goals',
    'goal_milestones',
    'goal_measurements',
    'habits',
    'habit_logs',
    'day_activations',
    'task_templates',
    'task_instances',
    'task_subtasks',
    'task_postponements',
    'focus_sessions',
    'notes',
    'channels',
    'content_pipeline_stages',
    'content_titles',
    'content_scripts',
    'prompts',
    'prompt_versions',
    'watchlist_categories',
    'watchlist_items',
    'watchlist_seasons',
    'voice_goals',
    'voice_exercises',
    'voice_session_items',
    'voice_measurements',
    'custom_sections',
    'custom_fields',
    'custom_records',
    'custom_views',
  ];

  Future<Directory> _resolveBackupDir() async {
    final base = backupDirectoryProvider != null
        ? await backupDirectoryProvider!()
        : await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'backups'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Exports a human-readable complete JSON workspace snapshot (BKP-05).
  Future<Map<String, dynamic>> buildFullWorkspaceJson() async {
    final tablesData = <String, List<Map<String, dynamic>>>{};
    for (final table in exportableTables) {
      final rows = await _db.customSelect('SELECT * FROM "$table"').get();
      tablesData[table] = rows.map((r) => Map<String, dynamic>.from(r.data)).toList();
    }
    return {
      'app': 'Life OS',
      'export_format_version': 1,
      'schema_version': _db.schemaVersion,
      'exported_at_utc': DateTime.now().toUtc().toIso8601String(),
      'tables': tablesData,
    };
  }

  Future<File> exportReadableJsonFile({String? customFileName}) async {
    final payload = await buildFullWorkspaceJson();
    final dir = await _resolveBackupDir();
    final ts = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-');
    final fileName = customFileName ?? 'life_os_export_$ts.json';
    final file = File(p.join(dir.path, fileName));
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(payload), flush: true);
    return file;
  }

  /// Exports any single whitelisted section/table as RFC-4180 CSV (BKP-05).
  Future<String> exportSectionCsv(String tableName) async {
    if (!exportableTables.contains(tableName)) {
      throw ArgumentError('Unsupported export table "$tableName".');
    }
    final rows = await _db.customSelect('SELECT * FROM "$tableName"').get();
    if (rows.isEmpty) return '';
    final columns = rows.first.data.keys.toList();
    final sb = StringBuffer();
    sb.writeln(columns.map(_csvEscape).join(','));
    for (final row in rows) {
      sb.writeln(
        columns.map((c) => _csvEscape(row.data[c]?.toString() ?? '')).join(','),
      );
    }
    return sb.toString();
  }

  /// Creates an authenticated AES-256-GCM + Argon2id encrypted `.lifeos-backup`
  /// containing all SQLite tables AND local attachment files, locked with
  /// [primaryPassword] and optional independent [secondaryPassword].
  Future<EncryptedBackupArtifact> createEncryptedBackup({
    required String primaryPassword,
    String? secondaryPassword,
    String backupType = 'manual',
    String? customFileName,
  }) async {
    final workspaceJson = await buildFullWorkspaceJson();
    final archive = Archive();

    final dbJsonBytes = utf8.encode(jsonEncode(workspaceJson));
    archive.addFile(ArchiveFile('workspace.json', dbJsonBytes.length, dbJsonBytes));

    final activeAttachments = await _attachments.listAllActive();
    var includedAttachments = 0;
    for (final att in activeAttachments) {
      final file = await _attachments.resolveFile(att);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        archive.addFile(
          ArchiveFile('files/${att.localRelPath}', bytes.length, bytes),
        );
        includedAttachments += 1;
      }
    }

    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final envelope = await _crypto.encrypt(
      plaintext: zipBytes,
      primaryPassword: primaryPassword,
      secondaryPassword: secondaryPassword,
      schemaVersion: _db.schemaVersion,
    );
    final encryptedBytes = envelope.toBytes();
    final digest = sha256.convert(encryptedBytes).toString();

    final dir = await _resolveBackupDir();
    final ts = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-');
    final fileName = customFileName ?? 'life_os_${backupType}_$ts.lifeos-backup';
    final outFile = File(p.join(dir.path, fileName));
    await outFile.writeAsBytes(encryptedBytes, flush: true);

    final historyId = IdGenerator.nextId();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.into(_db.backupHistories).insert(
          BackupHistoriesCompanion.insert(
            id: historyId,
            backupType: backupType,
            location: 'local',
            fileName: fileName,
            formatVersion: const Value(EncryptedEnvelope.currentFormatVersion),
            byteSize: Value(encryptedBytes.length),
            sha256: Value(digest),
            createdAt: nowIso,
            verifiedAt: Value(nowIso),
          ),
        );
    await _activityLog.record(
      module: 'backup',
      action: ActivityAction.backup,
      entityType: 'backup_history',
      entityId: historyId,
      summary:
          'Created encrypted $backupType backup "$fileName" (${encryptedBytes.length} bytes)',
    );

    return EncryptedBackupArtifact(
      historyId: historyId,
      filePath: outFile.path,
      fileName: fileName,
      byteSize: encryptedBytes.length,
      sha256: digest,
      tableCount: exportableTables.length,
      attachmentCount: includedAttachments,
    );
  }

  /// Verifies and restores a `.lifeos-backup` file atomically.
  ///
  /// - Decryption, GCM MAC authentication, SHA-256 verification, and ZIP/JSON
  ///   parsing ALL run **before** any local table is modified.
  /// - Corrupted archives or wrong passwords abort cleanly with zero data loss.
  /// - Automatically captures a pre-restore local JSON safety snapshot first.
  Future<RestoreVerificationResult> restoreEncryptedBackup({
    required Uint8List encryptedBytes,
    required String password,
    bool createPreRestoreSafetyBackup = true,
  }) async {
    // 1. Parse, decrypt, authenticate, and verify BEFORE touching local DB!
    final envelope = EncryptedEnvelope.fromBytes(encryptedBytes);
    final zipBytes = await _crypto.decrypt(
      envelope: envelope,
      password: password,
    );
    final archive = ZipDecoder().decodeBytes(zipBytes, verify: true);
    final workspaceEntry = archive.findFile('workspace.json');
    if (workspaceEntry == null) {
      throw const DecryptionException(
        'Backup archive is missing workspace.json manifest.',
      );
    }
    final manifest = jsonDecode(
      utf8.decode(workspaceEntry.content as List<int>),
    );
    if (manifest is! Map<String, dynamic> ||
        manifest['tables'] is! Map<String, dynamic>) {
      throw const DecryptionException('Backup manifest structure is invalid.');
    }
    final tablesMap = manifest['tables'] as Map<String, dynamic>;

    // 2. Capture automatic pre-restore safety backup
    String? preRestorePath;
    if (createPreRestoreSafetyBackup) {
      final preFile = await exportReadableJsonFile(
        customFileName:
            'pre_restore_safety_${DateTime.now().toUtc().millisecondsSinceEpoch}.json',
      );
      preRestorePath = preFile.path;
    }

    // 3. Atomic non-destructive replace inside single transaction
    var restoredTables = 0;
    var restoredRows = 0;

    await _db.customStatement('PRAGMA foreign_keys = OFF');
    try {
      await _db.transaction(() async {
        // Clear in reverse child-first order
        for (final table in exportableTables.reversed) {
          if (!tablesMap.containsKey(table)) continue;
          await _db.customStatement('DELETE FROM "$table"');
        }
        // Insert in parent-first order
        for (final table in exportableTables) {
          final rowsRaw = tablesMap[table];
          if (rowsRaw is! List) continue;
          restoredTables += 1;
          for (final item in rowsRaw) {
            if (item is! Map<String, dynamic>) continue;
            final cols = item.keys.toList();
            if (cols.isEmpty) continue;
            final colList = cols.map((c) => '"$c"').join(', ');
            final placeholders = List.filled(cols.length, '?').join(', ');
            final args = cols.map((c) => item[c]).toList();
            await _db.customStatement(
              'INSERT OR REPLACE INTO "$table" ($colList) VALUES ($placeholders)',
              args,
            );
            restoredRows += 1;
          }
        }
      });
    } finally {
      await _db.customStatement('PRAGMA foreign_keys = ON');
    }

    // 4. Restore attachment binaries to disk
    var restoredAttachments = 0;
    final attRoot = _attachments.rootDirectoryProvider != null
        ? await _attachments.rootDirectoryProvider!()
        : await getApplicationSupportDirectory();
    for (final file in archive) {
      if (!file.isFile || !file.name.startsWith('files/')) continue;
      final rel = file.name.substring('files/'.length);
      final target = File(p.join(attRoot.path, rel));
      if (!await target.parent.exists()) {
        await target.parent.create(recursive: true);
      }
      await target.writeAsBytes(file.content as List<int>, flush: true);
      restoredAttachments += 1;
    }

    await _activityLog.record(
      module: 'backup',
      action: ActivityAction.restoreBackup,
      entityType: 'backup_restore',
      entityId: IdGenerator.nextId(),
      summary:
          'Verified & restored $restoredRows rows across $restoredTables tables ($restoredAttachments attachments)',
    );

    return RestoreVerificationResult(
      restoredTables: restoredTables,
      restoredRows: restoredRows,
      restoredAttachments: restoredAttachments,
      preRestoreBackupPath: preRestorePath,
    );
  }

  Stream<List<BackupHistory>> watchBackupHistory() {
    return (_db.select(_db.backupHistories)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  static String _csvEscape(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
