import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/relationships/entity_link_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/services/tags/tags_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../../goals/data/goal_repository.dart';
import '../../tasks/data/task_repository.dart';

/// Supported Quick Note destination routes (Section 5F).
///
/// Every Quick Note appears in BOTH its chosen destination and central Notes.
enum NoteDestination {
  general('general', 'General Notes'),
  script('script', 'Script'),
  title('title', 'Title'),
  prompt('prompt', 'Prompt'),
  customSection('custom_section', 'Custom Section');

  const NoteDestination(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static NoteDestination fromString(String raw) {
    return NoteDestination.values.firstWhere(
      (e) => e.dbValue == raw,
      orElse: () => NoteDestination.general,
    );
  }
}

/// Combined multi-filter specification for Central Notes (date + category +
/// destination + tag + archive).
class NoteFilter {
  const NoteFilter({
    this.searchText = '',
    this.destination,
    this.category,
    this.tagId,
    this.fromDate,
    this.toDate,
    this.includeArchived = false,
  });

  final String searchText;
  final NoteDestination? destination;
  final String? category;
  final String? tagId;
  final String? fromDate;
  final String? toDate;
  final bool includeArchived;
}

/// Offline-first repository for Global Quick Notes & Central Notes (Section 5F).
class NoteRepository {
  NoteRepository(
    this._db,
    this._search,
    this._tags,
    this._links,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final TagsService _tags;
  final EntityLinkService _links;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  /// Creates a Quick Note routed to [destination]. Always persists in `notes`
  /// so it appears in both Central Notes and the destination's filtered query.
  Future<Note> createNote({
    required String title,
    String bodyMarkdown = '',
    String category = 'general',
    NoteDestination destination = NoteDestination.general,
    String? destinationTargetId,
    String? customSectionId,
    LocalDate? noteDate,
    List<String> tagIds = const [],
    DateTime? now,
  }) async {
    final trimmedTitle = title.trim().isEmpty
        ? _deriveTitleFromBody(bodyMarkdown)
        : title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError('Quick Note requires a title or note content.');
    }

    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final dateStr =
        (noteDate ?? LocalDate.fromDateTime(ts.toLocal())).toIsoString();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.notes).insert(
            NotesCompanion.insert(
              id: id,
              title: trimmedTitle,
              bodyMarkdown: Value(bodyMarkdown.trim()),
              category: Value(category.trim()),
              destinationType: Value(destination.dbValue),
              destinationTargetId: Value(destinationTargetId),
              customSectionId: Value(customSectionId),
              noteDate: dateStr,
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );

      final tagNames = <String>[];
      for (final tagId in tagIds) {
        await _tags.attachTag(
          tagId: tagId,
          entityType: 'note',
          entityId: id,
        );
        final tag = await (_db.select(_db.tags)
              ..where((t) => t.id.equals(tagId)))
            .getSingleOrNull();
        if (tag != null) tagNames.add(tag.name);
      }

      if (destinationTargetId != null) {
        await _links.createLink(
          sourceType: 'note',
          sourceId: id,
          targetType: destination.dbValue,
          targetId: destinationTargetId,
          relationLabel: 'quick_note_destination',
        );
      }

      await _search.upsertDocument(
        entityType: 'note',
        entityId: id,
        module: 'notes',
        category: category.trim(),
        itemDate: dateStr,
        title: trimmedTitle,
        body: bodyMarkdown.trim(),
        customText: destination.label,
        tagsText: tagNames.join(' '),
      );
      await _syncJournal.recordMutation(
        tableName: 'notes',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'title': trimmedTitle,
          'destination_type': destination.dbValue,
          'category': category.trim(),
          'note_date': dateStr,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'notes',
        action: ActivityAction.create,
        entityType: 'note',
        entityId: id,
        summary: 'Captured Quick Note "$trimmedTitle" → ${destination.label}',
        now: ts,
      );
    });

    return (_db.select(_db.notes)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Watches Central Notes applying all combined filters (date + category +
  /// destination + tag + archive + text).
  Stream<List<Note>> watchNotes([NoteFilter filter = const NoteFilter()]) {
    return watchTables(
      _db,
      [_db.notes, _db.entityTags],
      () async {
      Set<String>? tagMatchedIds;
      if (filter.tagId != null && filter.tagId!.isNotEmpty) {
        final ids = await _tags.findEntityIdsByTag(
          tagId: filter.tagId!,
          entityType: 'note',
        );
        tagMatchedIds = ids.toSet();
        if (tagMatchedIds.isEmpty) return const <Note>[];
      }

      final query = _db.select(_db.notes)
        ..where((t) {
          var expr = t.deletedAt.isNull();
          if (!filter.includeArchived) {
            expr = expr & t.archivedAt.isNull();
          }
          if (filter.destination != null) {
            expr = expr & t.destinationType.equals(filter.destination!.dbValue);
          }
          if (filter.category != null && filter.category!.isNotEmpty) {
            expr = expr & t.category.equals(filter.category!);
          }
          if (filter.fromDate != null && filter.fromDate!.isNotEmpty) {
            expr = expr & t.noteDate.isBiggerOrEqualValue(filter.fromDate!);
          }
          if (filter.toDate != null && filter.toDate!.isNotEmpty) {
            expr = expr & t.noteDate.isSmallerOrEqualValue(filter.toDate!);
          }
          if (tagMatchedIds != null) {
            expr = expr & t.id.isIn(tagMatchedIds);
          }
          return expr;
        })
        ..orderBy([
          (t) => OrderingTerm.desc(t.isPinned),
          (t) => OrderingTerm.desc(t.noteDate),
          (t) => OrderingTerm.desc(t.createdAt),
        ]);

      final rows = await query.get();
      final needle = filter.searchText.trim().toLowerCase();
      if (needle.isEmpty) return rows;
      return rows
          .where(
            (n) =>
                n.title.toLowerCase().contains(needle) ||
                n.bodyMarkdown.toLowerCase().contains(needle) ||
                n.category.toLowerCase().contains(needle),
          )
          .toList();
    });
  }

  /// Watches notes routed to a specific destination (`script`, `title`,
  /// `prompt`, `custom_section`) so destination modules surface Quick Notes
  /// automatically.
  Stream<List<Note>> watchByDestination(
    NoteDestination destination, {
    String? customSectionId,
  }) {
    return (_db.select(_db.notes)
          ..where((t) {
            var expr = t.deletedAt.isNull() &
                t.archivedAt.isNull() &
                t.destinationType.equals(destination.dbValue);
            if (customSectionId != null) {
              expr = expr & t.customSectionId.equals(customSectionId);
            }
            return expr;
          })
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> togglePin(String noteId) async {
    final existing = await (_db.select(_db.notes)
          ..where((t) => t.id.equals(noteId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.notes)..where((t) => t.id.equals(noteId))).write(
      NotesCompanion(
        isPinned: Value(!existing.isPinned),
        updatedAt: Value(nowIso),
      ),
    );
  }

  Future<void> archiveNote(String noteId, {bool archive = true}) async {
    final existing = await (_db.select(_db.notes)
          ..where((t) => t.id.equals(noteId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.notes)..where((t) => t.id.equals(noteId))).write(
        NotesCompanion(
          archivedAt: Value(archive ? nowIso : null),
          updatedAt: Value(nowIso),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'note',
        entityId: noteId,
        isArchived: archive,
      );
      await _activityLog.record(
        module: 'notes',
        action: archive ? ActivityAction.archive : ActivityAction.restore,
        entityType: 'note',
        entityId: noteId,
        summary: '${archive ? 'Archived' : 'Restored'} note "${existing.title}"',
      );
    });
  }

  Future<void> moveToTrash(String noteId) async {
    final existing = await (_db.select(_db.notes)
          ..where((t) => t.id.equals(noteId)))
        .getSingle();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.notes)..where((t) => t.id.equals(noteId))).write(
        NotesCompanion(
          deletedAt: Value(nowIso),
          updatedAt: Value(nowIso),
        ),
      );
      await _search.removeDocument(entityType: 'note', entityId: noteId);
      await _activityLog.record(
        module: 'notes',
        action: ActivityAction.delete,
        entityType: 'note',
        entityId: noteId,
        summary: 'Moved note "${existing.title}" to Trash',
      );
    });
  }

  /// Converts a Note into a manual Task and connects them via Universal
  /// Relationships (`converted_from_note`).
  Future<TaskInstance> convertNoteToTask({
    required Note note,
    required TaskRepository taskRepo,
    required LocalDate dueDate,
  }) async {
    final task = await taskRepo.createManualTask(
      title: note.title,
      description: note.bodyMarkdown,
      category: note.category,
      dueDate: dueDate,
    );
    await _links.createLink(
      sourceType: 'note',
      sourceId: note.id,
      targetType: 'task_instance',
      targetId: task.id,
      relationLabel: 'converted_to_task',
    );
    return task;
  }

  /// Converts a Note into a Goal and connects them via Universal Relationships.
  Future<Goal> convertNoteToGoal({
    required Note note,
    required GoalRepository goalRepo,
  }) async {
    final goal = await goalRepo.createGoal(
      name: note.title,
      description: note.bodyMarkdown,
      category: note.category,
    );
    await _links.createLink(
      sourceType: 'note',
      sourceId: note.id,
      targetType: 'goal',
      targetId: goal.id,
      relationLabel: 'converted_to_goal',
    );
    return goal;
  }

  static String _deriveTitleFromBody(String body) {
    final firstLine = body.trim().split('\n').first.trim();
    if (firstLine.length <= 60) return firstLine;
    return '${firstLine.substring(0, 57)}…';
  }
}
