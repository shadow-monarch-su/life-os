import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as raw_sqlite;

/// Result of creating and verifying a local SQLite safety backup.
class LocalSafetyBackupResult {
  const LocalSafetyBackupResult({
    required this.filePath,
    required this.fileName,
    required this.byteSize,
    required this.sha256Hex,
    required this.integrityOk,
  });

  final String filePath;
  final String fileName;
  final int byteSize;
  final String sha256Hex;
  final bool integrityOk;
}

/// Creates atomic, verified local SQLite safety snapshots via `VACUUM INTO`
/// before schema migrations, restore operations, or manual safety requests.
abstract final class DatabaseBackupHelper {
  /// Executes `VACUUM INTO` on an open Drift database connection to write a
  /// consistent standalone copy even while WAL mode is active, then verifies
  /// `PRAGMA integrity_check` and computes SHA-256.
  static Future<LocalSafetyBackupResult> createSafetySnapshot({
    required GeneratedDatabase database,
    required Directory backupDirectory,
    required String prefix,
  }) async {
    if (!backupDirectory.existsSync()) {
      backupDirectory.createSync(recursive: true);
    }

    final stamp = DateTime.now()
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final fileName = '${prefix}_$stamp.sqlite';
    final targetPath = p.join(backupDirectory.path, fileName);
    final escapedPath = targetPath.replaceAll("'", "''");

    await database.customStatement("VACUUM INTO '$escapedPath'");

    final file = File(targetPath);
    if (!file.existsSync()) {
      throw StateError('Safety backup file was not created at $targetPath');
    }

    final integrityOk = verifySqliteFileIntegrity(targetPath);
    if (!integrityOk) {
      throw StateError('Safety backup failed SQLite PRAGMA integrity_check');
    }

    final bytes = await file.readAsBytes();
    final digest = sha256.convert(bytes).toString();

    return LocalSafetyBackupResult(
      filePath: targetPath,
      fileName: fileName,
      byteSize: bytes.length,
      sha256Hex: digest,
      integrityOk: integrityOk,
    );
  }

  /// Opens a standalone SQLite snapshot read-only and verifies `integrity_check`.
  static bool verifySqliteFileIntegrity(String filePath) {
    final db = raw_sqlite.sqlite3.open(
      filePath,
      mode: raw_sqlite.OpenMode.readOnly,
    );
    try {
      final result = db.select('PRAGMA integrity_check;');
      if (result.isEmpty) return false;
      return result.first.values.first?.toString().toLowerCase() == 'ok';
    } finally {
      db.close();
    }
  }
}
