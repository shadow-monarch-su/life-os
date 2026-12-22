import 'package:drift/drift.dart';

/// Shared audit, soft-archive, 6-month Trash soft-delete, and incremental sync
/// metadata columns included on every user-owned entity table.
mixin SyncableEntityColumns on Table {
  TextColumn get id => text()();
  TextColumn get createdAt => text()();
  TextColumn get updatedAt => text()();

  /// Non-null when archived in its module Archive (separate from Trash).
  TextColumn get archivedAt => text().nullable()();

  /// Non-null when moved to Trash (retained 180 days before auto-purge).
  TextColumn get deletedAt => text().nullable()();

  /// Monotonically incremented per entity edit for optimistic conflict detection.
  IntColumn get syncVersion => integer().withDefault(const Constant(1))();

  /// Device UUID that authored the latest change.
  TextColumn get lastModifiedBy => text().withDefault(const Constant('local'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
