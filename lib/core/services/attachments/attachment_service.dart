import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../database/app_database.dart';
import '../../database/table_watch_helper.dart';
import '../../utils/id_generator.dart';
import '../activity/activity_log_service.dart';
import '../sync/sync_journal_service.dart';

/// Content-addressed local attachment store for documents, images, scripts,
/// prompt references, custom section files, and voice recordings.
///
/// Files are stored on disk under `<root>/attachments/<sha256_prefix>/<sha256>.<ext>`
/// (outside SQLite BLOBs) and deduplicated by SHA-256 hash.
class AttachmentService {
  AttachmentService(
    this._db,
    this._syncJournal,
    this._activityLog, {
    this.rootDirectoryProvider,
  });

  final AppDatabase _db;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;
  final Future<Directory> Function()? rootDirectoryProvider;

  Future<Directory> _resolveAttachmentsRoot() async {
    final base = rootDirectoryProvider != null
        ? await rootDirectoryProvider!()
        : await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'attachments'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Stores raw bytes as a deduplicated local attachment linked to an entity.
  Future<Attachment> saveBytes({
    required String entityType,
    required String entityId,
    required String fileName,
    required List<int> bytes,
    String? mimeType,
    DateTime? now,
  }) async {
    final sanitizedName = p.basename(fileName.trim().isEmpty ? 'file.bin' : fileName.trim());
    final ext = p.extension(sanitizedName).toLowerCase();
    final digest = sha256.convert(bytes).toString();
    final prefix = digest.substring(0, 2);
    final relPath = p.join('attachments', prefix, '$digest$ext');

    final root = await _resolveAttachmentsRoot();
    final bucketDir = Directory(p.join(root.path, prefix));
    if (!await bucketDir.exists()) {
      await bucketDir.create(recursive: true);
    }
    final targetFile = File(p.join(bucketDir.path, '$digest$ext'));
    if (!await targetFile.exists()) {
      await targetFile.writeAsBytes(bytes, flush: true);
    }

    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final resolvedMime = mimeType ?? _guessMimeType(ext);

    await _db.transaction(() async {
      await _db.into(_db.attachments).insert(
            AttachmentsCompanion.insert(
              id: id,
              entityType: entityType,
              entityId: entityId,
              fileName: sanitizedName,
              mimeType: resolvedMime,
              byteSize: bytes.length,
              sha256: digest,
              localRelPath: relPath,
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'attachments',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'entity_type': entityType,
          'entity_id': entityId,
          'file_name': sanitizedName,
          'sha256': digest,
          'byte_size': bytes.length,
        },
        now: ts,
      );
      await _activityLog.record(
        module: entityType,
        action: ActivityAction.create,
        entityType: 'attachment',
        entityId: id,
        summary: 'Attached "$sanitizedName" (${bytes.length} bytes)',
        now: ts,
      );
    });

    return (_db.select(_db.attachments)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Copies an existing local file into the content-addressed attachment store.
  Future<Attachment> saveFromFile({
    required String entityType,
    required String entityId,
    required File sourceFile,
    String? customFileName,
    String? mimeType,
  }) async {
    final bytes = await sourceFile.readAsBytes();
    return saveBytes(
      entityType: entityType,
      entityId: entityId,
      fileName: customFileName ?? p.basename(sourceFile.path),
      bytes: bytes,
      mimeType: mimeType,
    );
  }

  /// Resolves the absolute [File] on disk for an [Attachment].
  Future<File> resolveFile(Attachment attachment) async {
    final base = rootDirectoryProvider != null
        ? await rootDirectoryProvider!()
        : await getApplicationSupportDirectory();
    return File(p.join(base.path, attachment.localRelPath));
  }

  Stream<List<Attachment>> watchForEntity({
    required String entityType,
    required String entityId,
  }) {
    return watchTables(_db, [_db.attachments], () {
      return (_db.select(_db.attachments)
            ..where(
              (t) =>
                  t.entityType.equals(entityType) &
                  t.entityId.equals(entityId) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();
    });
  }

  Future<List<Attachment>> listAllActive() {
    return (_db.select(_db.attachments)..where((t) => t.deletedAt.isNull()))
        .get();
  }

  Future<void> softDeleteAttachment(String attachmentId) async {
    final existing = await (_db.select(_db.attachments)
          ..where((t) => t.id.equals(attachmentId)))
        .getSingleOrNull();
    if (existing == null) return;
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.attachments)
            ..where((t) => t.id.equals(attachmentId)))
          .write(
        AttachmentsCompanion(
          deletedAt: Value(iso),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'attachments',
        entityId: attachmentId,
        op: SyncOp.softDelete,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'deleted_at': iso},
      );
    });
  }

  static String _guessMimeType(String ext) {
    return switch (ext) {
      '.txt' => 'text/plain',
      '.md' => 'text/markdown',
      '.pdf' => 'application/pdf',
      '.json' => 'application/json',
      '.csv' => 'text/csv',
      '.png' => 'image/png',
      '.jpg' || '.jpeg' => 'image/jpeg',
      '.webp' => 'image/webp',
      '.m4a' => 'audio/mp4',
      '.wav' => 'audio/wav',
      '.mp3' => 'audio/mpeg',
      _ => 'application/octet-stream',
    };
  }
}
