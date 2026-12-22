import 'package:drift/drift.dart';

import '../../database/app_database.dart';

/// Filter criteria for offline SQLite FTS5 Global Search.
class GlobalSearchQuery {
  const GlobalSearchQuery({
    this.text = '',
    this.module,
    this.category,
    this.includeArchived = false,
    this.fromDate,
    this.toDate,
    this.limit = 50,
  });

  final String text;
  final String? module;
  final String? category;
  final bool includeArchived;
  final String? fromDate; // YYYY-MM-DD
  final String? toDate; // YYYY-MM-DD
  final int limit;
}

/// Ranked result item returned by offline FTS5 Global Search.
class GlobalSearchHit {
  const GlobalSearchHit({
    required this.entityType,
    required this.entityId,
    required this.module,
    required this.category,
    required this.isArchived,
    required this.itemDate,
    required this.title,
    required this.bodySnippet,
    required this.customText,
    required this.tagsText,
  });

  final String entityType;
  final String entityId;
  final String module;
  final String category;
  final bool isArchived;
  final String itemDate;
  final String title;
  final String bodySnippet;
  final String customText;
  final String tagsText;
}

/// Offline full-text search engine backed by SQLite FTS5 (`search_index`) across
/// all built-in modules and Custom No-Code Sections (Section 6).
class GlobalSearchService {
  GlobalSearchService(this._db);

  final AppDatabase _db;

  /// Atomically replaces or inserts a document into the FTS5 `search_index`.
  Future<void> upsertDocument({
    required String entityType,
    required String entityId,
    required String module,
    required String title,
    String category = '',
    bool isArchived = false,
    String itemDate = '',
    String body = '',
    String customText = '',
    String tagsText = '',
  }) async {
    await _db.transaction(() async {
      await _db.customStatement(
        'DELETE FROM search_index WHERE entity_type = ? AND entity_id = ?',
        [entityType, entityId],
      );
      await _db.customStatement(
        'INSERT INTO search_index ('
        'entity_type, entity_id, module, category, is_archived, item_date, '
        'title, body, custom_text, tags_text'
        ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          entityType,
          entityId,
          module,
          category,
          isArchived ? '1' : '0',
          itemDate,
          title,
          body,
          customText,
          tagsText,
        ],
      );
    });
  }

  /// Removes a trashed or permanently deleted entity from search results.
  Future<void> removeDocument({
    required String entityType,
    required String entityId,
  }) async {
    await _db.customStatement(
      'DELETE FROM search_index WHERE entity_type = ? AND entity_id = ?',
      [entityType, entityId],
    );
  }

  /// Updates whether an indexed document is marked archived (archived items
  /// remain searchable when `includeArchived` is enabled).
  Future<void> updateArchiveState({
    required String entityType,
    required String entityId,
    required bool isArchived,
  }) async {
    final rows = await _db.customSelect(
      'SELECT module, category, item_date, title, body, custom_text, tags_text '
      'FROM search_index WHERE entity_type = ? AND entity_id = ? LIMIT 1',
      variables: [
        Variable.withString(entityType),
        Variable.withString(entityId),
      ],
    ).get();
    if (rows.isEmpty) return;
    final r = rows.first;
    await upsertDocument(
      entityType: entityType,
      entityId: entityId,
      module: r.read<String>('module'),
      category: r.read<String>('category'),
      isArchived: isArchived,
      itemDate: r.read<String>('item_date'),
      title: r.read<String>('title'),
      body: r.read<String>('body'),
      customText: r.read<String>('custom_text'),
      tagsText: r.read<String>('tags_text'),
    );
  }

  /// Executes an offline ranked search across titles, content, custom fields,
  /// and tags with combined module, category, date, and archive filters.
  Future<List<GlobalSearchHit>> search(GlobalSearchQuery query) async {
    final whereClauses = <String>[];
    final vars = <Variable<Object>>[];

    final ftsExpr = _buildSafeFtsExpression(query.text);
    final hasText = ftsExpr != null;
    if (hasText) {
      whereClauses.add('search_index MATCH ?');
      vars.add(Variable.withString(ftsExpr));
    }

    if (!query.includeArchived) {
      whereClauses.add("is_archived = '0'");
    }
    if (query.module != null && query.module!.isNotEmpty) {
      whereClauses.add('module = ?');
      vars.add(Variable.withString(query.module!));
    }
    if (query.category != null && query.category!.isNotEmpty) {
      whereClauses.add('category = ?');
      vars.add(Variable.withString(query.category!));
    }
    if (query.fromDate != null && query.fromDate!.isNotEmpty) {
      whereClauses.add('item_date >= ?');
      vars.add(Variable.withString(query.fromDate!));
    }
    if (query.toDate != null && query.toDate!.isNotEmpty) {
      whereClauses.add('item_date <= ?');
      vars.add(Variable.withString(query.toDate!));
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';
    final orderSql = hasText
        ? 'ORDER BY bm25(search_index, 0, 0, 0, 0, 0, 0, 8.0, 2.0, 2.0, 4.0) ASC'
        : 'ORDER BY item_date DESC';

    vars.add(Variable.withInt(query.limit));

    final rows = await _db.customSelect(
      'SELECT entity_type, entity_id, module, category, is_archived, '
      'item_date, title, body, custom_text, tags_text '
      'FROM search_index $whereSql $orderSql LIMIT ?',
      variables: vars,
    ).get();

    return rows
        .map(
          (r) => GlobalSearchHit(
            entityType: r.read<String>('entity_type'),
            entityId: r.read<String>('entity_id'),
            module: r.read<String>('module'),
            category: r.read<String>('category'),
            isArchived: r.read<String>('is_archived') == '1',
            itemDate: r.read<String>('item_date'),
            title: r.read<String>('title'),
            bodySnippet: r.read<String>('body'),
            customText: r.read<String>('custom_text'),
            tagsText: r.read<String>('tags_text'),
          ),
        )
        .toList();
  }

  /// Sanitizes arbitrary user input into safe FTS5 prefix tokens so quotes,
  /// dashes, or boolean operators never throw SQLite syntax errors.
  static String? _buildSafeFtsExpression(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    final tokens = cleaned
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .map((t) => '"$t"*')
        .toList();
    if (tokens.isEmpty) return null;
    return tokens.join(' AND ');
  }
}
