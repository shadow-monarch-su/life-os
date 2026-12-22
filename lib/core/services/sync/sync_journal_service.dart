import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../utils/hlc_clock.dart';
import '../../utils/id_generator.dart';

/// Standard sync journal operation kinds.
abstract final class SyncOp {
  static const String upsert = 'upsert';
  static const String softDelete = 'soft_delete';
  static const String archive = 'archive';
  static const String restore = 'restore';
  static const String purge = 'purge';
}

/// Append-only local change journal and conflict ledger backing future
/// incremental encrypted Google Drive synchronization (ADR-008).
class SyncJournalService {
  SyncJournalService(this._db);

  final AppDatabase _db;
  HlcClock? _clock;

  Future<HlcClock> _ensureClock() async {
    if (_clock != null) return _clock!;
    final deviceId = await _db.getOrCreateDeviceId();
    _clock = HlcClock(deviceId: deviceId);
    return _clock!;
  }

  /// Appends a deterministic change-journal record for any local mutation.
  Future<int> recordMutation({
    required String tableName,
    required String entityId,
    required String op,
    required Map<String, Object?> changedFields,
    int baseVersion = 0,
    int newVersion = 1,
    DateTime? now,
  }) async {
    final clock = await _ensureClock();
    final ts = (now ?? DateTime.now()).toUtc();
    final hlc = clock.next(ts);

    return _db.into(_db.syncJournalEntries).insert(
          SyncJournalEntriesCompanion.insert(
            entryId: IdGenerator.nextId(),
            deviceId: clock.deviceId,
            hlcTs: hlc,
            entityTableName: tableName,
            entityId: entityId,
            op: op,
            baseVersion: Value(baseVersion),
            newVersion: Value(newVersion),
            changedFieldsJson: Value(jsonEncode(changedFields)),
            createdAt: ts.toIso8601String(),
          ),
        );
  }

  /// Streams count of local mutations waiting for incremental upload.
  Stream<int> watchPendingUploadCount() {
    final query = _db.select(_db.syncJournalEntries)
      ..where((t) => t.uploadedAt.isNull());
    return query.watch().map((rows) => rows.length);
  }

  /// Returns all unuploaded journal rows in strict sequence order.
  Future<List<SyncJournalEntry>> getPendingEntries({int limit = 250}) {
    final query = _db.select(_db.syncJournalEntries)
      ..where((t) => t.uploadedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.seq)])
      ..limit(limit);
    return query.get();
  }

  /// Marks a contiguous batch of sequences as uploaded.
  Future<void> markUploadedThrough(int maxSeq, {DateTime? now}) async {
    final ts = (now ?? DateTime.now()).toUtc().toIso8601String();
    await (_db.update(_db.syncJournalEntries)
          ..where(
            (t) => t.seq.isSmallerOrEqualValue(maxSeq) & t.uploadedAt.isNull(),
          ))
        .write(SyncJournalEntriesCompanion(uploadedAt: Value(ts)));
  }

  /// Preserves a divergent remote edit non-destructively for user resolution.
  Future<String> recordConflict({
    required String tableName,
    required String entityId,
    required Map<String, Object?> localPayload,
    required Map<String, Object?> remotePayload,
    required String remoteDeviceId,
    DateTime? now,
  }) async {
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc().toIso8601String();
    await _db.into(_db.syncConflicts).insert(
          SyncConflictsCompanion.insert(
            id: id,
            entityTableName: tableName,
            entityId: entityId,
            localPayloadJson: jsonEncode(localPayload),
            remotePayloadJson: jsonEncode(remotePayload),
            remoteDeviceId: remoteDeviceId,
            detectedAt: ts,
          ),
        );
    return id;
  }

  /// Streams unresolved sync conflicts.
  Stream<List<SyncConflict>> watchOpenConflicts() {
    return (_db.select(_db.syncConflicts)
          ..where((t) => t.resolvedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.detectedAt)]))
        .watch();
  }

  /// Marks a conflict resolved with the chosen strategy (`keep_local`,
  /// `keep_remote`, `keep_both`, `merged`).
  Future<void> markConflictResolved({
    required String conflictId,
    required String strategy,
    DateTime? now,
  }) async {
    final ts = (now ?? DateTime.now()).toUtc().toIso8601String();
    await (_db.update(_db.syncConflicts)
          ..where((t) => t.id.equals(conflictId)))
        .write(
      SyncConflictsCompanion(
        resolvedAt: Value(ts),
        resolutionStrategy: Value(strategy),
      ),
    );
  }
}
