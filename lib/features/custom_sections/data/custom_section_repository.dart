import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/relationships/entity_link_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';

/// All 11 typed field kinds supported by the Custom No-Code Section Builder
/// (Section 5J — CSB-02).
enum CustomFieldType {
  text('text', 'Text'),
  longText('long_text', 'Long Text'),
  number('number', 'Number'),
  date('date', 'Date'),
  checkbox('checkbox', 'Checkbox'),
  select('select', 'Select'),
  multiSelect('multi_select', 'Multi-Select'),
  url('url', 'URL'),
  files('files', 'Files'),
  images('images', 'Images'),
  relationship('relationship', 'Relationship');

  const CustomFieldType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static CustomFieldType fromString(String raw) {
    return CustomFieldType.values.firstWhere(
      (t) => t.dbValue == raw,
      orElse: () => CustomFieldType.text,
    );
  }
}

/// All 5 view layouts supported for any Custom Section (CSB-03).
enum CustomViewType {
  list('list', 'List'),
  gallery('gallery', 'Gallery'),
  table('table', 'Table'),
  calendar('calendar', 'Calendar'),
  board('board', 'Board');

  const CustomViewType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static CustomViewType fromString(String raw) {
    return CustomViewType.values.firstWhere(
      (v) => v.dbValue == raw,
      orElse: () => CustomViewType.list,
    );
  }
}

/// Parsed Custom Section schema bundle including its ordered fields & views.
class CustomSectionSchema {
  const CustomSectionSchema({
    required this.section,
    required this.fields,
    required this.views,
  });

  final CustomSection section;
  final List<CustomField> fields;
  final List<CustomView> views;
}

/// Parsed Custom Record with decoded typed field values keyed by `field.id`.
class ParsedCustomRecord {
  const ParsedCustomRecord({
    required this.record,
    required this.values,
  });

  final CustomRecord record;
  final Map<String, dynamic> values;
}

/// Offline-first repository powering the Custom No-Code Section Builder
/// (Section 5J — day-one extensibility engine).
class CustomSectionRepository {
  CustomSectionRepository(
    this._db,
    this._search,
    this._links,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final EntityLinkService _links;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  Future<CustomSection> createSection({
    required String name,
    String description = '',
    String iconName = 'layers',
    DateTime? now,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Section name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final defaultViewId = IdGenerator.nextId();
    final slug = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final existing = await (_db.select(_db.customSections)
          ..where((t) => t.deletedAt.isNull()))
        .get();

    await _db.transaction(() async {
      await _db.into(_db.customSections).insert(
            CustomSectionsCompanion.insert(
              id: id,
              name: trimmed,
              slug: slug.isEmpty ? 'section_$id' : slug,
              description: Value(description.trim()),
              iconName: Value(iconName),
              defaultViewId: Value(defaultViewId),
              sortOrder: Value(existing.length),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _db.into(_db.customViews).insert(
            CustomViewsCompanion.insert(
              id: defaultViewId,
              sectionId: id,
              name: 'Default List',
              viewType: const Value('list'),
              sortOrder: const Value(0),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'custom_sections',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'slug': slug},
        now: ts,
      );
      await _activityLog.record(
        module: 'custom_sections',
        action: ActivityAction.changeCustomSection,
        entityType: 'custom_section',
        entityId: id,
        summary: 'Created custom section "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.customSections)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<CustomField> addField({
    required String sectionId,
    required String name,
    required CustomFieldType fieldType,
    List<String> selectOptions = const [],
    bool isRequired = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Field name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final existing = await (_db.select(_db.customFields)
          ..where((t) => t.sectionId.equals(sectionId) & t.deletedAt.isNull()))
        .get();

    final config = <String, dynamic>{};
    if (selectOptions.isNotEmpty) {
      config['options'] = selectOptions;
    }

    await _db.transaction(() async {
      await _db.into(_db.customFields).insert(
            CustomFieldsCompanion.insert(
              id: id,
              sectionId: sectionId,
              name: trimmed,
              fieldType: fieldType.dbValue,
              configJson: Value(jsonEncode(config)),
              isRequired: Value(isRequired),
              sortOrder: Value(existing.length),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'custom_fields',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'field_type': fieldType.dbValue},
      );
      await _activityLog.record(
        module: 'custom_sections',
        action: ActivityAction.changeCustomSection,
        entityType: 'custom_field',
        entityId: id,
        summary: 'Added ${fieldType.label} field "$trimmed"',
      );
    });

    return (_db.select(_db.customFields)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<CustomView> addView({
    required String sectionId,
    required String name,
    required CustomViewType viewType,
    String? groupByFieldId,
  }) async {
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final existing = await (_db.select(_db.customViews)
          ..where((t) => t.sectionId.equals(sectionId) & t.deletedAt.isNull()))
        .get();

    await _db.into(_db.customViews).insert(
          CustomViewsCompanion.insert(
            id: id,
            sectionId: sectionId,
            name: name.trim().isEmpty ? viewType.label : name.trim(),
            viewType: Value(viewType.dbValue),
            groupByFieldId: Value(groupByFieldId),
            sortOrder: Value(existing.length),
            createdAt: iso,
            updatedAt: iso,
            lastModifiedBy: Value(deviceId),
          ),
        );
    return (_db.select(_db.customViews)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<CustomRecord> createRecord({
    required String sectionId,
    required String primaryTitle,
    Map<String, dynamic> fieldValues = const {},
    String? sourceNoteId,
    DateTime? now,
  }) async {
    final trimmed = primaryTitle.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        primaryTitle,
        'primaryTitle',
        'Record title cannot be empty.',
      );
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.customRecords).insert(
            CustomRecordsCompanion.insert(
              id: id,
              sectionId: sectionId,
              primaryTitle: trimmed,
              valuesJson: Value(jsonEncode(fieldValues)),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );

      if (sourceNoteId != null) {
        await _links.createLink(
          sourceType: 'note',
          sourceId: sourceNoteId,
          targetType: 'custom_record',
          targetId: id,
          relationLabel: 'promoted_to_custom_record',
          cardinality: RelationCardinality.manyToMany,
        );
      }

      // Index ALL custom field values into SQLite FTS5 Global Search!
      final flattenedValues = _flattenValuesForSearch(fieldValues);
      await _search.upsertDocument(
        entityType: 'custom_record',
        entityId: id,
        module: 'custom_sections',
        category: sectionId,
        itemDate: LocalDate.fromDateTime(ts.toLocal()).toIsoString(),
        title: trimmed,
        body: '',
        customText: flattenedValues,
      );
      await _syncJournal.recordMutation(
        tableName: 'custom_records',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'section_id': sectionId, 'primary_title': trimmed},
        now: ts,
      );
      await _activityLog.record(
        module: 'custom_sections',
        action: ActivityAction.create,
        entityType: 'custom_record',
        entityId: id,
        summary: 'Created custom record "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.customRecords)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> updateRecord({
    required String recordId,
    String? primaryTitle,
    Map<String, dynamic>? fieldValues,
  }) async {
    final existing = await (_db.select(_db.customRecords)
          ..where((t) => t.id.equals(recordId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;
    final nextTitle = primaryTitle?.trim().isNotEmpty == true
        ? primaryTitle!.trim()
        : existing.primaryTitle;
    final nextValues = fieldValues ?? _decodeValues(existing.valuesJson);

    await _db.transaction(() async {
      await (_db.update(_db.customRecords)..where((t) => t.id.equals(recordId)))
          .write(
        CustomRecordsCompanion(
          primaryTitle: Value(nextTitle),
          valuesJson: Value(jsonEncode(nextValues)),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.upsertDocument(
        entityType: 'custom_record',
        entityId: recordId,
        module: 'custom_sections',
        category: existing.sectionId,
        title: nextTitle,
        body: '',
        customText: _flattenValuesForSearch(nextValues),
        isArchived: existing.archivedAt != null,
      );
      await _syncJournal.recordMutation(
        tableName: 'custom_records',
        entityId: recordId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'primary_title': nextTitle},
      );
    });
  }

  Future<void> toggleFavoriteSection(String sectionId) async {
    final existing = await (_db.select(_db.customSections)
          ..where((t) => t.id.equals(sectionId)))
        .getSingle();
    await (_db.update(_db.customSections)..where((t) => t.id.equals(sectionId)))
        .write(
      CustomSectionsCompanion(
        isFavorite: Value(!existing.isFavorite),
        updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
      ),
    );
  }

  Future<void> archiveSection(String sectionId, {bool archive = true}) async {
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.customSections)..where((t) => t.id.equals(sectionId)))
        .write(
      CustomSectionsCompanion(
        archivedAt: Value(archive ? iso : null),
        updatedAt: Value(iso),
      ),
    );
  }

  Future<void> moveRecordToTrash(String recordId) async {
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.customRecords)..where((t) => t.id.equals(recordId)))
          .write(
        CustomRecordsCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
      );
      await _search.removeDocument(
        entityType: 'custom_record',
        entityId: recordId,
      );
    });
  }

  Stream<List<CustomSectionSchema>> watchSections({bool includeArchived = false}) {
    return watchTables(
      _db,
      [_db.customSections, _db.customFields, _db.customViews],
      () async {
        final sections = await (_db.select(_db.customSections)
              ..where((t) {
                var expr = t.deletedAt.isNull();
                if (!includeArchived) {
                  expr = expr & t.archivedAt.isNull();
                }
                return expr;
              })
              ..orderBy([
                (t) => OrderingTerm.desc(t.isFavorite),
                (t) => OrderingTerm.asc(t.sortOrder),
              ]))
            .get();
        if (sections.isEmpty) return const <CustomSectionSchema>[];

        final fields = await (_db.select(_db.customFields)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();
        final views = await (_db.select(_db.customViews)
              ..where((t) => t.deletedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

        return sections
            .map(
              (s) => CustomSectionSchema(
                section: s,
                fields: fields.where((f) => f.sectionId == s.id).toList(),
                views: views.where((v) => v.sectionId == s.id).toList(),
              ),
            )
            .toList();
      },
    );
  }

  Stream<List<ParsedCustomRecord>> watchRecords(String sectionId) {
    return watchTables(_db, [_db.customRecords], () async {
      final rows = await (_db.select(_db.customRecords)
            ..where(
              (t) =>
                  t.sectionId.equals(sectionId) &
                  t.deletedAt.isNull() &
                  t.archivedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .get();
      return rows
          .map(
            (r) => ParsedCustomRecord(
              record: r,
              values: _decodeValues(r.valuesJson),
            ),
          )
          .toList();
    });
  }

  static Map<String, dynamic> _decodeValues(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static List<String> parseSelectOptions(CustomField field) {
    try {
      final decoded = jsonDecode(field.configJson);
      if (decoded is Map<String, dynamic> && decoded['options'] is List) {
        return (decoded['options'] as List).map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return const [];
  }

  static String _flattenValuesForSearch(Map<String, dynamic> values) {
    final parts = <String>[];
    for (final v in values.values) {
      if (v == null) continue;
      if (v is List) {
        parts.add(v.join(' '));
      } else {
        parts.add(v.toString());
      }
    }
    return parts.join(' ');
  }
}
