import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../activity/activity_log_service.dart';
import '../search/global_search_service.dart';
import '../sync/sync_journal_service.dart';

/// Descriptor of a soft-deleted record currently residing in Trash.
class TrashEntry {
  const TrashEntry({
    required this.tableName,
    required this.entityType,
    required this.module,
    required this.entityId,
    required this.title,
    required this.deletedAtUtc,
    required this.daysRemaining,
  });

  final String tableName;
  final String entityType;
  final String module;
  final String entityId;
  final String title;
  final DateTime deletedAtUtc;
  final int daysRemaining;
}

class _TrashTableSpec {
  const _TrashTableSpec({
    required this.tableName,
    required this.entityType,
    required this.module,
    required this.titleColumn,
  });

  final String tableName;
  final String entityType;
  final String module;
  final String titleColumn;
}

/// Unified 6-month (180-day) Trash retention, restoration, manual permanent
/// deletion, and automatic expiration purge service (Section 6).
///
/// Trash (`deleted_at IS NOT NULL`) is strictly separate from module Archives
/// (`archived_at IS NOT NULL`).
class TrashService {
  TrashService(
    this._db,
    this._search,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  static const int defaultRetentionDays = 180;

  /// Whitelisted user-owned tables participating in 6-month Trash retention.
  static const List<_TrashTableSpec> _managedTables = [
    _TrashTableSpec(
      tableName: 'task_templates',
      entityType: 'task_template',
      module: 'tasks',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'task_instances',
      entityType: 'task_instance',
      module: 'tasks',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'goals',
      entityType: 'goal',
      module: 'goals',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'habits',
      entityType: 'habit',
      module: 'habits',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'notes',
      entityType: 'note',
      module: 'notes',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'channels',
      entityType: 'channel',
      module: 'content_studio',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'content_titles',
      entityType: 'content_title',
      module: 'content_studio',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'content_scripts',
      entityType: 'content_script',
      module: 'content_studio',
      titleColumn: 'script_title',
    ),
    _TrashTableSpec(
      tableName: 'prompts',
      entityType: 'prompt',
      module: 'prompt_library',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'watchlist_items',
      entityType: 'watchlist_item',
      module: 'watchlist',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'voice_goals',
      entityType: 'voice_goal',
      module: 'deep_voice',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'voice_exercises',
      entityType: 'voice_exercise',
      module: 'deep_voice',
      titleColumn: 'title',
    ),
    _TrashTableSpec(
      tableName: 'custom_sections',
      entityType: 'custom_section',
      module: 'custom_sections',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'custom_records',
      entityType: 'custom_record',
      module: 'custom_sections',
      titleColumn: 'primary_title',
    ),
    _TrashTableSpec(
      tableName: 'tags',
      entityType: 'tag',
      module: 'tags',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'templates',
      entityType: 'template',
      module: 'templates',
      titleColumn: 'name',
    ),
    _TrashTableSpec(
      tableName: 'automation_rules',
      entityType: 'automation_rule',
      module: 'automations',
      titleColumn: 'name',
    ),
  ];

  static _TrashTableSpec _requireSpec(String tableName) {
    return _managedTables.firstWhere(
      (s) => s.tableName == tableName,
      orElse: () => throw ArgumentError.value(
        tableName,
        'tableName',
        'Table is not managed by TrashService.',
      ),
    );
  }

  /// Lists all soft-deleted items currently in Trash sorted newest-deleted first.
  Future<List<TrashEntry>> listTrashedItems({
    DateTime? now,
    int retentionDays = defaultRetentionDays,
  }) async {
    final referenceNow = (now ?? DateTime.now()).toUtc();
    final entries = <TrashEntry>[];

    for (final spec in _managedTables) {
      final rows = await _db.customSelect(
        'SELECT id, ${spec.titleColumn} AS item_title, deleted_at '
        'FROM ${spec.tableName} WHERE deleted_at IS NOT NULL',
      ).get();

      for (final row in rows) {
        final deletedIso = row.read<String>('deleted_at');
        final deletedAt = DateTime.tryParse(deletedIso)?.toUtc() ?? referenceNow;
        final expiresAt = deletedAt.add(Duration(days: retentionDays));
        final remaining = expiresAt.difference(referenceNow).inDays;

        entries.add(
          TrashEntry(
            tableName: spec.tableName,
            entityType: spec.entityType,
            module: spec.module,
            entityId: row.read<String>('id'),
            title: row.read<String>('item_title'),
            deletedAtUtc: deletedAt,
            daysRemaining: remaining < 0 ? 0 : remaining,
          ),
        );
      }
    }

    entries.sort((a, b) => b.deletedAtUtc.compareTo(a.deletedAtUtc));
    return entries;
  }

  /// Restores a trashed record back to active state without touching its
  /// archive state (`archived_at` remains preserved).
  Future<void> restoreItem({
    required String tableName,
    required String entityId,
  }) async {
    final spec = _requireSpec(tableName);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.customStatement(
        'UPDATE ${spec.tableName} '
        'SET deleted_at = NULL, updated_at = ?, '
        'sync_version = sync_version + 1, last_modified_by = ? '
        'WHERE id = ?',
        [nowIso, deviceId, entityId],
      );
      await _syncJournal.recordMutation(
        tableName: spec.tableName,
        entityId: entityId,
        op: SyncOp.restore,
        changedFields: {'deleted_at': null, 'updated_at': nowIso},
      );
      await _activityLog.record(
        module: spec.module,
        action: ActivityAction.restore,
        entityType: spec.entityType,
        entityId: entityId,
        summary: 'Restored ${spec.entityType} from Trash',
      );
    });
  }

  /// Permanently deletes a single record from Trash along with its FTS5 search
  /// entry, tag links, and universal relationships.
  Future<void> permanentlyDeleteItem({
    required String tableName,
    required String entityId,
  }) async {
    final spec = _requireSpec(tableName);

    await _db.transaction(() async {
      await _db.customStatement(
        'DELETE FROM ${spec.tableName} WHERE id = ? AND deleted_at IS NOT NULL',
        [entityId],
      );
      await _search.removeDocument(
        entityType: spec.entityType,
        entityId: entityId,
      );
      await (_db.delete(_db.entityTags)
            ..where(
              (t) =>
                  t.entityType.equals(spec.entityType) &
                  t.entityId.equals(entityId),
            ))
          .go();
      await (_db.delete(_db.entityLinks)
            ..where(
              (t) =>
                  (t.sourceType.equals(spec.entityType) &
                      t.sourceId.equals(entityId)) |
                  (t.targetType.equals(spec.entityType) &
                      t.targetId.equals(entityId)),
            ))
          .go();
      await _syncJournal.recordMutation(
        tableName: spec.tableName,
        entityId: entityId,
        op: SyncOp.purge,
        changedFields: {'purged': true},
      );
      await _activityLog.record(
        module: spec.module,
        action: ActivityAction.permanentDelete,
        entityType: spec.entityType,
        entityId: entityId,
        summary: 'Permanently deleted ${spec.entityType} from Trash',
      );
    });
  }

  /// Automatically purges all Trash items older than [retentionDays] (default
  /// 180 days / 6 months). Archived records with `deleted_at IS NULL` are
  /// strictly untouched.
  Future<int> purgeExpiredTrash({
    DateTime? now,
    int retentionDays = defaultRetentionDays,
  }) async {
    final cutoff =
        (now ?? DateTime.now()).toUtc().subtract(Duration(days: retentionDays));
    final cutoffIso = cutoff.toIso8601String();
    var purgedTotal = 0;

    for (final spec in _managedTables) {
      final expiredRows = await _db.customSelect(
        'SELECT id FROM ${spec.tableName} '
        'WHERE deleted_at IS NOT NULL AND deleted_at <= ?',
        variables: [Variable.withString(cutoffIso)],
      ).get();

      for (final row in expiredRows) {
        final id = row.read<String>('id');
        await permanentlyDeleteItem(tableName: spec.tableName, entityId: id);
        purgedTotal += 1;
      }
    }

    return purgedTotal;
  }
}
