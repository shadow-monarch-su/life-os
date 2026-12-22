import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../../custom_sections/data/custom_section_repository.dart';
import '../../goals/data/goal_repository.dart';
import '../../notes/data/note_repository.dart';
import '../../prompts/data/prompt_repository.dart';
import '../../tasks/data/task_repository.dart';

/// Offline Universal Template Library (Section 6 — GLB-09).
///
/// Applying a template creates an independent copy in the target module rather
/// than live-linking so editing a template never corrupts created records.
class TemplateRepository {
  TemplateRepository(
    this._db,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  Future<Template> createTemplate({
    required String name,
    required String targetModule,
    required Map<String, dynamic> payload,
    String description = '',
    String category = 'general',
    String? customSectionId,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Template name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.templates).insert(
            TemplatesCompanion.insert(
              id: id,
              name: trimmed,
              description: Value(description.trim()),
              targetModule: targetModule,
              customSectionId: Value(customSectionId),
              payloadJson: Value(jsonEncode(payload)),
              category: Value(category.trim()),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'templates',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'target_module': targetModule},
      );
      await _activityLog.record(
        module: 'templates',
        action: ActivityAction.create,
        entityType: 'template',
        entityId: id,
        summary: 'Saved template "$trimmed" for $targetModule',
      );
    });

    return (_db.select(_db.templates)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<Template> duplicateTemplate(Template source) {
    return createTemplate(
      name: '${source.name} (Copy)',
      targetModule: source.targetModule,
      payload: decodePayload(source),
      description: source.description,
      category: source.category,
      customSectionId: source.customSectionId,
    );
  }

  Future<void> archiveTemplate(String id, {bool archive = true}) async {
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.templates)..where((t) => t.id.equals(id))).write(
      TemplatesCompanion(
        archivedAt: Value(archive ? iso : null),
        updatedAt: Value(iso),
      ),
    );
  }

  Future<void> moveToTrash(String id) async {
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.templates)..where((t) => t.id.equals(id))).write(
      TemplatesCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
    );
  }

  /// Instantiates a standalone copy from [template] into its target module.
  /// Returns the newly created record's ID.
  Future<String> applyTemplate({
    required Template template,
    required TaskRepository taskRepo,
    required GoalRepository goalRepo,
    required NoteRepository noteRepo,
    required PromptRepository promptRepo,
    required CustomSectionRepository customSectionRepo,
    LocalDate? targetDate,
  }) async {
    final payload = decodePayload(template);
    final title = (payload['title'] as String?)?.trim().isNotEmpty == true
        ? payload['title'] as String
        : template.name;

    switch (template.targetModule) {
      case 'tasks':
        final created = await taskRepo.createManualTask(
          title: title,
          description: (payload['description'] as String?) ?? '',
          priority: (payload['priority'] as String?) ?? 'medium',
          category: (payload['category'] as String?) ?? template.category,
          dueDate: targetDate ?? LocalDate.today(),
        );
        return created.id;
      case 'goals':
        final created = await goalRepo.createGoal(
          name: title,
          description: (payload['description'] as String?) ?? '',
          category: (payload['category'] as String?) ?? template.category,
        );
        return created.id;
      case 'notes':
        final created = await noteRepo.createNote(
          title: title,
          bodyMarkdown: (payload['body'] as String?) ?? '',
          category: (payload['category'] as String?) ?? template.category,
          noteDate: targetDate ?? LocalDate.today(),
        );
        return created.id;
      case 'prompt_library':
        final created = await promptRepo.createPrompt(
          title: title,
          description: (payload['description'] as String?) ?? '',
          mainPrompt: (payload['mainPrompt'] as String?) ?? title,
          targetPlatform: (payload['targetPlatform'] as String?) ?? 'universal',
        );
        return created.id;
      case 'custom_sections':
        final sectionId = template.customSectionId ??
            (payload['sectionId'] as String? ?? '');
        final fields = payload['values'] is Map<String, dynamic>
            ? payload['values'] as Map<String, dynamic>
            : const <String, dynamic>{};
        final created = await customSectionRepo.createRecord(
          sectionId: sectionId,
          primaryTitle: title,
          fieldValues: fields,
        );
        return created.id;
      default:
        final created = await noteRepo.createNote(
          title: title,
          bodyMarkdown: (payload['body'] as String?) ?? template.description,
          category: template.category,
          noteDate: targetDate ?? LocalDate.today(),
        );
        return created.id;
    }
  }

  Stream<List<Template>> watchTemplates({
    String? targetModule,
    bool archivedOnly = false,
  }) {
    return watchTables(_db, [_db.templates], () {
      return (_db.select(_db.templates)
            ..where((t) {
              var expr = t.deletedAt.isNull() &
                  (archivedOnly
                      ? t.archivedAt.isNotNull()
                      : t.archivedAt.isNull());
              if (targetModule != null && targetModule.isNotEmpty) {
                expr = expr & t.targetModule.equals(targetModule);
              }
              return expr;
            })
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .get();
    });
  }

  static Map<String, dynamic> decodePayload(Template template) {
    try {
      final decoded = jsonDecode(template.payloadJson);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }
}
