import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../utils/id_generator.dart';
import '../activity/activity_log_service.dart';
import '../sync/sync_journal_service.dart';

/// Global and module-scoped Tags service supporting create, rename, atomic
/// merge, soft-delete, and multi-tag attachments across all built-in & custom
/// records (Section 6).
class TagsService {
  TagsService(this._db, this._syncJournal, this._activityLog);

  final AppDatabase _db;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  static String normalize(String raw) =>
      raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  /// Creates a new global (`scopeModule == null`) or module-scoped tag.
  Future<Tag> createTag({
    required String name,
    String? scopeModule,
    String colorToken = 'accent',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Tag name cannot be empty.');
    }
    final norm = normalize(trimmed);
    final existing = await (_db.select(_db.tags)
          ..where(
            (t) =>
                t.normalizedName.equals(norm) &
                (scopeModule == null
                    ? t.scopeModule.isNull()
                    : t.scopeModule.equals(scopeModule)) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (existing != null) return existing;

    final id = IdGenerator.nextId();
    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.tags).insert(
            TagsCompanion.insert(
              id: id,
              name: trimmed,
              normalizedName: norm,
              scopeModule: Value(scopeModule),
              colorToken: Value(colorToken),
              createdAt: now,
              updatedAt: now,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'tags',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'name': trimmed,
          'scope_module': scopeModule,
          'color_token': colorToken,
        },
      );
      await _activityLog.record(
        module: 'tags',
        action: ActivityAction.create,
        entityType: 'tag',
        entityId: id,
        summary: 'Created tag "$trimmed"',
      );
    });

    return (_db.select(_db.tags)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Renames an existing tag cleanly across all attached entities.
  Future<void> renameTag({
    required String tagId,
    required String newName,
  }) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(newName, 'newName', 'Tag name cannot be empty.');
    }
    final existing = await (_db.select(_db.tags)
          ..where((t) => t.id.equals(tagId)))
        .getSingle();
    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.tags)..where((t) => t.id.equals(tagId))).write(
        TagsCompanion(
          name: Value(trimmed),
          normalizedName: Value(normalize(trimmed)),
          updatedAt: Value(now),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'tags',
        entityId: tagId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'name': trimmed},
      );
      await _activityLog.record(
        module: 'tags',
        action: ActivityAction.edit,
        entityType: 'tag',
        entityId: tagId,
        summary: 'Renamed tag "${existing.name}" to "$trimmed"',
      );
    });
  }

  /// Atomically merges [sourceTagId] into [targetTagId]:
  /// - Reassigns every attached `entity_tags` row without duplicates
  /// - Soft-deletes [sourceTagId] into Trash (recoverable for 6 months)
  Future<int> mergeTags({
    required String sourceTagId,
    required String targetTagId,
  }) async {
    if (sourceTagId == targetTagId) {
      throw ArgumentError('Cannot merge a tag into itself.');
    }
    final source = await (_db.select(_db.tags)
          ..where((t) => t.id.equals(sourceTagId)))
        .getSingle();
    final target = await (_db.select(_db.tags)
          ..where((t) => t.id.equals(targetTagId)))
        .getSingle();

    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    var movedCount = 0;

    await _db.transaction(() async {
      final attachments = await (_db.select(_db.entityTags)
            ..where((t) => t.tagId.equals(sourceTagId)))
          .get();

      for (final row in attachments) {
        await _db.into(_db.entityTags).insert(
              EntityTagsCompanion.insert(
                tagId: targetTagId,
                entityType: row.entityType,
                entityId: row.entityId,
                createdAt: row.createdAt,
              ),
              mode: InsertMode.insertOrIgnore,
            );
        movedCount += 1;
      }

      await (_db.delete(_db.entityTags)
            ..where((t) => t.tagId.equals(sourceTagId)))
          .go();

      final nextVersion = source.syncVersion + 1;
      await (_db.update(_db.tags)..where((t) => t.id.equals(sourceTagId))).write(
        TagsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );

      await _syncJournal.recordMutation(
        tableName: 'tags',
        entityId: sourceTagId,
        op: SyncOp.softDelete,
        baseVersion: source.syncVersion,
        newVersion: nextVersion,
        changedFields: {'merged_into': targetTagId, 'deleted_at': now},
      );
      await _activityLog.record(
        module: 'tags',
        action: ActivityAction.mergeTags,
        entityType: 'tag',
        entityId: targetTagId,
        summary: 'Merged tag "${source.name}" into "${target.name}"',
        metadata: {'source_id': sourceTagId, 'reassigned_links': movedCount},
      );
    });

    return movedCount;
  }

  /// Soft-deletes a tag into Trash (6-month retention).
  Future<void> deleteTag(String tagId) async {
    final existing = await (_db.select(_db.tags)
          ..where((t) => t.id.equals(tagId)))
        .getSingle();
    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.tags)..where((t) => t.id.equals(tagId))).write(
        TagsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'tags',
        entityId: tagId,
        op: SyncOp.softDelete,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'deleted_at': now},
      );
      await _activityLog.record(
        module: 'tags',
        action: ActivityAction.delete,
        entityType: 'tag',
        entityId: tagId,
        summary: 'Moved tag "${existing.name}" to Trash',
      );
    });
  }

  Future<void> attachTag({
    required String tagId,
    required String entityType,
    required String entityId,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _db.into(_db.entityTags).insert(
          EntityTagsCompanion.insert(
            tagId: tagId,
            entityType: entityType,
            entityId: entityId,
            createdAt: now,
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  Future<void> detachTag({
    required String tagId,
    required String entityType,
    required String entityId,
  }) async {
    await (_db.delete(_db.entityTags)
          ..where(
            (t) =>
                t.tagId.equals(tagId) &
                t.entityType.equals(entityType) &
                t.entityId.equals(entityId),
          ))
        .go();
  }

  Stream<List<Tag>> watchTags({String? scopeModule}) {
    final q = _db.select(_db.tags)
      ..where((t) {
        var expr = t.deletedAt.isNull() & t.archivedAt.isNull();
        if (scopeModule != null) {
          expr = expr &
              (t.scopeModule.isNull() | t.scopeModule.equals(scopeModule));
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.name)]);
    return q.watch();
  }

  Future<List<Tag>> getTagsForEntity({
    required String entityType,
    required String entityId,
  }) async {
    final joined = _db.select(_db.tags).join([
      innerJoin(_db.entityTags, _db.entityTags.tagId.equalsExp(_db.tags.id)),
    ])
      ..where(
        _db.entityTags.entityType.equals(entityType) &
            _db.entityTags.entityId.equals(entityId) &
            _db.tags.deletedAt.isNull(),
      );
    final rows = await joined.get();
    return rows.map((r) => r.readTable(_db.tags)).toList();
  }

  Future<List<String>> findEntityIdsByTag({
    required String tagId,
    required String entityType,
  }) async {
    final rows = await (_db.select(_db.entityTags)
          ..where(
            (t) => t.tagId.equals(tagId) & t.entityType.equals(entityType),
          ))
        .get();
    return rows.map((r) => r.entityId).toList();
  }
}
