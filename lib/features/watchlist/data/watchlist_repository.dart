import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';

/// Enriched Watchlist entry paired with its category and optional seasons.
class WatchlistEntry {
  const WatchlistEntry({
    required this.item,
    required this.category,
    required this.seasons,
  });

  final WatchlistItem item;
  final WatchlistCategory category;
  final List<WatchlistSeason> seasons;

  int get effectiveTotalEpisodes {
    if (seasons.isNotEmpty) {
      return seasons.fold<int>(0, (sum, s) => sum + s.totalEpisodes);
    }
    return item.totalEpisodes ?? 0;
  }

  int get effectiveWatchedEpisodes {
    if (seasons.isNotEmpty) {
      return seasons.fold<int>(0, (sum, s) => sum + s.watchedEpisodes);
    }
    return item.watchedEpisodes;
  }

  int get remainingEpisodes {
    final rem = effectiveTotalEpisodes - effectiveWatchedEpisodes;
    return rem < 0 ? 0 : rem;
  }

  double get progressRate {
    if (effectiveTotalEpisodes <= 0) {
      return item.status == 'completed' ? 1.0 : 0.0;
    }
    return (effectiveWatchedEpisodes / effectiveTotalEpisodes).clamp(0.0, 1.0);
  }

  Map<String, dynamic> get customProperties {
    try {
      final decoded = jsonDecode(item.customPropertiesJson);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return const {};
  }
}

/// Offline-first Watchlist repository supporting built-in + custom categories,
/// episode & season progress, and automatic move-to-Archive upon completion
/// (Section 5H).
class WatchlistRepository {
  WatchlistRepository(
    this._db,
    this._search,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  Stream<List<WatchlistCategory>> watchCategories() {
    return watchTables(_db, [_db.watchlistCategories], () {
      return (_db.select(_db.watchlistCategories)
            ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.name),
            ]))
          .get();
    });
  }

  Future<WatchlistCategory> createCategory({
    required String name,
    bool isEpisodic = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Category name cannot be empty.');
    }
    final existing = await (_db.select(_db.watchlistCategories)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.watchlistCategories).insert(
            WatchlistCategoriesCompanion.insert(
              id: id,
              name: trimmed,
              isEpisodic: Value(isEpisodic),
              isBuiltIn: const Value(false),
              sortOrder: Value(existing.length),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'watchlist_categories',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'is_episodic': isEpisodic},
      );
    });

    return (_db.select(_db.watchlistCategories)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<WatchlistItem> createItem({
    required String categoryId,
    required String title,
    String url = '',
    int? totalEpisodes,
    int watchedEpisodes = 0,
    String notes = '',
    Map<String, dynamic> customProperties = const {},
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final completed =
        totalEpisodes != null && totalEpisodes > 0 && watchedEpisodes >= totalEpisodes;

    await _db.transaction(() async {
      await _db.into(_db.watchlistItems).insert(
            WatchlistItemsCompanion.insert(
              id: id,
              categoryId: categoryId,
              title: trimmed,
              url: Value(url.trim()),
              totalEpisodes: Value(totalEpisodes),
              watchedEpisodes: Value(watchedEpisodes),
              status: Value(
                completed
                    ? 'completed'
                    : (watchedEpisodes > 0 ? 'watching' : 'plan_to_watch'),
              ),
              notes: Value(notes.trim()),
              customPropertiesJson: Value(jsonEncode(customProperties)),
              completedAt: Value(completed ? iso : null),
              archivedAt: Value(completed ? iso : null),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _search.upsertDocument(
        entityType: 'watchlist_item',
        entityId: id,
        module: 'watchlist',
        category: categoryId,
        itemDate: LocalDate.fromDateTime(ts.toLocal()).toIsoString(),
        title: trimmed,
        body: '$url $notes'.trim(),
        isArchived: completed,
      );
      await _syncJournal.recordMutation(
        tableName: 'watchlist_items',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'title': trimmed,
          'category_id': categoryId,
          'watched_episodes': watchedEpisodes,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'watchlist',
        action: ActivityAction.create,
        entityType: 'watchlist_item',
        entityId: id,
        summary: 'Added "$trimmed" to Watchlist',
        now: ts,
      );
    });

    return (_db.select(_db.watchlistItems)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Advances watched episode count by [delta] and automatically archives the
  /// entry into Watchlist Archive once `watchedEpisodes >= totalEpisodes`.
  Future<void> updateEpisodeProgress({
    required String itemId,
    required int watchedEpisodes,
    double? rating,
  }) async {
    final existing = await (_db.select(_db.watchlistItems)
          ..where((t) => t.id.equals(itemId)))
        .getSingle();
    final clamped = existing.totalEpisodes != null && existing.totalEpisodes! > 0
        ? watchedEpisodes.clamp(0, existing.totalEpisodes!)
        : (watchedEpisodes < 0 ? 0 : watchedEpisodes);
    final reachedEnd =
        existing.totalEpisodes != null && existing.totalEpisodes! > 0 && clamped >= existing.totalEpisodes!;
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.watchlistItems)..where((t) => t.id.equals(itemId)))
          .write(
        WatchlistItemsCompanion(
          watchedEpisodes: Value(clamped),
          status: Value(
            reachedEnd
                ? 'completed'
                : (clamped > 0 ? 'watching' : 'plan_to_watch'),
          ),
          rating: rating != null ? Value(rating) : const Value.absent(),
          completedAt: reachedEnd ? Value(iso) : const Value(null),
          archivedAt: reachedEnd ? Value(iso) : const Value(null),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'watchlist_item',
        entityId: itemId,
        isArchived: reachedEnd,
      );
      await _syncJournal.recordMutation(
        tableName: 'watchlist_items',
        entityId: itemId,
        op: reachedEnd ? SyncOp.archive : SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {
          'watched_episodes': clamped,
          'status': reachedEnd ? 'completed' : 'watching',
        },
      );
      if (reachedEnd) {
        await _activityLog.record(
          module: 'watchlist',
          action: ActivityAction.archive,
          entityType: 'watchlist_item',
          entityId: itemId,
          summary: 'Completed "${existing.title}" → Watchlist Archive',
        );
      }
    });
  }

  /// Marks any item (movie, website, or series) as watched & moves it to
  /// Watchlist Archive.
  Future<void> markWatched(String itemId, {bool watched = true}) async {
    final existing = await (_db.select(_db.watchlistItems)
          ..where((t) => t.id.equals(itemId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.watchlistItems)..where((t) => t.id.equals(itemId)))
          .write(
        WatchlistItemsCompanion(
          status: Value(watched ? 'completed' : 'plan_to_watch'),
          watchedEpisodes: Value(
            watched && existing.totalEpisodes != null
                ? existing.totalEpisodes!
                : (watched ? existing.watchedEpisodes : 0),
          ),
          completedAt: Value(watched ? iso : null),
          archivedAt: Value(watched ? iso : null),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'watchlist_item',
        entityId: itemId,
        isArchived: watched,
      );
      await _activityLog.record(
        module: 'watchlist',
        action: watched ? ActivityAction.archive : ActivityAction.restore,
        entityType: 'watchlist_item',
        entityId: itemId,
        summary: watched
            ? 'Marked "${existing.title}" watched → Watchlist Archive'
            : 'Restored "${existing.title}" from Watchlist Archive',
      );
    });
  }

  Future<void> moveToTrash(String itemId) async {
    final existing = await (_db.select(_db.watchlistItems)
          ..where((t) => t.id.equals(itemId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.watchlistItems)..where((t) => t.id.equals(itemId)))
          .write(
        WatchlistItemsCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
      );
      await _search.removeDocument(
        entityType: 'watchlist_item',
        entityId: itemId,
      );
      await _activityLog.record(
        module: 'watchlist',
        action: ActivityAction.delete,
        entityType: 'watchlist_item',
        entityId: itemId,
        summary: 'Moved "${existing.title}" to Trash',
      );
    });
  }

  Stream<List<WatchlistEntry>> watchItems({
    String? categoryId,
    bool archivedOnly = false,
  }) {
    return watchTables(
      _db,
      [_db.watchlistItems, _db.watchlistCategories, _db.watchlistSeasons],
      () async {
        final items = await (_db.select(_db.watchlistItems)
              ..where((t) {
                var expr = t.deletedAt.isNull() &
                    (archivedOnly
                        ? t.archivedAt.isNotNull()
                        : t.archivedAt.isNull());
                if (categoryId != null && categoryId.isNotEmpty) {
                  expr = expr & t.categoryId.equals(categoryId);
                }
                return expr;
              })
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
        if (items.isEmpty) return const <WatchlistEntry>[];

        final categories = await _db.select(_db.watchlistCategories).get();
        final seasons = await (_db.select(_db.watchlistSeasons)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.seasonNumber)]))
            .get();
        final catMap = {for (final c in categories) c.id: c};

        return [
          for (final item in items)
            if (catMap.containsKey(item.categoryId))
              WatchlistEntry(
                item: item,
                category: catMap[item.categoryId]!,
                seasons:
                    seasons.where((s) => s.watchlistItemId == item.id).toList(),
              ),
        ];
      },
    );
  }
}
