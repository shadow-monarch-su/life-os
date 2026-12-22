import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../utils/id_generator.dart';
import '../sync/sync_journal_service.dart';

/// Supported universal relationship cardinalities (Section 6).
enum RelationCardinality {
  oneToOne('one_to_one'),
  oneToMany('one_to_many'),
  manyToMany('many_to_many');

  const RelationCardinality(this.dbValue);
  final String dbValue;
}

/// Thrown when adding a link would violate a `one_to_one` or `one_to_many`
/// cardinality constraint.
class RelationCardinalityException implements Exception {
  const RelationCardinalityException(this.message);
  final String message;

  @override
  String toString() => 'RelationCardinalityException: $message';
}

/// Manages universal cross-module relationships (`1:1`, `1:N`, `M:N`) across
/// built-in and custom sections, preserving links through backup and sync.
class EntityLinkService {
  EntityLinkService(this._db, this._syncJournal);

  final AppDatabase _db;
  final SyncJournalService _syncJournal;

  /// Creates a validated cross-module link.
  ///
  /// - `oneToOne`: neither source nor target may already hold an active link
  ///   with the same [relationLabel].
  /// - `oneToMany`: a target (child) may belong to at most one source (parent)
  ///   for the same [relationLabel], while a source may link to many targets.
  /// - `manyToMany`: deduplicates exact `(source, target, label)` tuples.
  Future<EntityLink> createLink({
    required String sourceType,
    required String sourceId,
    required String targetType,
    required String targetId,
    String relationLabel = 'related_to',
    RelationCardinality cardinality = RelationCardinality.manyToMany,
  }) async {
    if (sourceType == targetType && sourceId == targetId) {
      throw ArgumentError('An entity cannot be linked to itself.');
    }

    // Deduplicate identical active link
    final existingExact = await (_db.select(_db.entityLinks)
          ..where(
            (t) =>
                t.sourceType.equals(sourceType) &
                t.sourceId.equals(sourceId) &
                t.targetType.equals(targetType) &
                t.targetId.equals(targetId) &
                t.relationLabel.equals(relationLabel) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();
    if (existingExact != null) return existingExact;

    if (cardinality == RelationCardinality.oneToOne) {
      final sourceUsed = await (_db.select(_db.entityLinks)
            ..where(
              (t) =>
                  t.sourceType.equals(sourceType) &
                  t.sourceId.equals(sourceId) &
                  t.relationLabel.equals(relationLabel) &
                  t.deletedAt.isNull(),
            ))
          .get();
      final targetUsed = await (_db.select(_db.entityLinks)
            ..where(
              (t) =>
                  t.targetType.equals(targetType) &
                  t.targetId.equals(targetId) &
                  t.relationLabel.equals(relationLabel) &
                  t.deletedAt.isNull(),
            ))
          .get();
      if (sourceUsed.isNotEmpty || targetUsed.isNotEmpty) {
        throw RelationCardinalityException(
          'A one-to-one "$relationLabel" link already exists for one of these records.',
        );
      }
    } else if (cardinality == RelationCardinality.oneToMany) {
      final targetParent = await (_db.select(_db.entityLinks)
            ..where(
              (t) =>
                  t.targetType.equals(targetType) &
                  t.targetId.equals(targetId) &
                  t.relationLabel.equals(relationLabel) &
                  t.deletedAt.isNull(),
            ))
          .get();
      if (targetParent.isNotEmpty) {
        throw RelationCardinalityException(
          'Target $targetType:$targetId already belongs to a parent under "$relationLabel" (1:N).',
        );
      }
    }

    final id = IdGenerator.nextId();
    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.entityLinks).insert(
            EntityLinksCompanion.insert(
              id: id,
              sourceType: sourceType,
              sourceId: sourceId,
              targetType: targetType,
              targetId: targetId,
              relationLabel: Value(relationLabel),
              cardinality: Value(cardinality.dbValue),
              createdAt: now,
              updatedAt: now,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'entity_links',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'source_type': sourceType,
          'source_id': sourceId,
          'target_type': targetType,
          'target_id': targetId,
          'relation_label': relationLabel,
          'cardinality': cardinality.dbValue,
        },
      );
    });

    return (_db.select(_db.entityLinks)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Soft-deletes a link cleanly so sync propagates removals across devices.
  Future<void> removeLink(String linkId) async {
    final existing = await (_db.select(_db.entityLinks)
          ..where((t) => t.id.equals(linkId)))
        .getSingleOrNull();
    if (existing == null) return;

    final now = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.entityLinks)..where((t) => t.id.equals(linkId)))
          .write(
        EntityLinksCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'entity_links',
        entityId: linkId,
        op: SyncOp.softDelete,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'deleted_at': now},
      );
    });
  }

  /// Returns all active bidirectional relationships touching `(entityType, entityId)`.
  Future<List<EntityLink>> getLinksFor({
    required String entityType,
    required String entityId,
  }) {
    return (_db.select(_db.entityLinks)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                ((t.sourceType.equals(entityType) &
                        t.sourceId.equals(entityId)) |
                    (t.targetType.equals(entityType) &
                        t.targetId.equals(entityId))),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Stream<List<EntityLink>> watchLinksFor({
    required String entityType,
    required String entityId,
  }) {
    return (_db.select(_db.entityLinks)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                ((t.sourceType.equals(entityType) &
                        t.sourceId.equals(entityId)) |
                    (t.targetType.equals(entityType) &
                        t.targetId.equals(entityId))),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }
}
