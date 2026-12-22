import 'package:drift/drift.dart';

// -----------------------------------------------------------------------------
// Incremental Sync Journal, Conflict Preservation & Backup Ledger (Day-One)
// -----------------------------------------------------------------------------

/// Append-only local change journal powering incremental encrypted Google Drive
/// delta synchronization without re-uploading the full database.
class SyncJournalEntries extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get entryId => text().unique()();
  TextColumn get deviceId => text()();

  /// Hybrid Logical Clock timestamp (`<isoUtc>#<counter>#<deviceShort>`).
  TextColumn get hlcTs => text()();
  TextColumn get entityTableName => text().named('table_name')();
  TextColumn get entityId => text()();
  TextColumn get op => text()(); // upsert | soft_delete | archive | restore | purge
  IntColumn get baseVersion => integer().withDefault(const Constant(0))();
  IntColumn get newVersion => integer().withDefault(const Constant(1))();
  TextColumn get changedFieldsJson => text().withDefault(const Constant('{}'))();
  TextColumn get uploadedAt => text().nullable()();
  TextColumn get createdAt => text()();
}

/// Last applied remote sequence watermark per peer device.
class SyncPeers extends Table {
  TextColumn get deviceId => text()();
  TextColumn get deviceName => text().withDefault(const Constant(''))();
  IntColumn get lastAppliedSeq => integer().withDefault(const Constant(0))();
  TextColumn get lastSeenAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {deviceId};
}

/// Preserved divergent concurrent edits across devices so user data is never
/// silently destroyed during synchronization.
class SyncConflicts extends Table {
  TextColumn get id => text()();
  TextColumn get entityTableName => text().named('table_name')();
  TextColumn get entityId => text()();
  TextColumn get localPayloadJson => text()();
  TextColumn get remotePayloadJson => text()();
  TextColumn get remoteDeviceId => text()();
  TextColumn get detectedAt => text()();
  TextColumn get resolvedAt => text().nullable()();
  TextColumn get resolutionStrategy => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Versioned ledger of local safety backups, daily auto backups, and manual
/// encrypted Google Drive backups with integrity verification timestamps.
class BackupHistories extends Table {
  TextColumn get id => text()();
  TextColumn get backupType => text()(); // auto_daily | manual | pre_migration | pre_restore
  TextColumn get location => text()(); // local | google_drive
  TextColumn get fileName => text()();
  TextColumn get driveFileId => text().nullable()();
  IntColumn get formatVersion => integer().withDefault(const Constant(1))();
  IntColumn get byteSize => integer().withDefault(const Constant(0))();
  TextColumn get sha256 => text().withDefault(const Constant(''))();
  TextColumn get createdAt => text()();
  TextColumn get verifiedAt => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
