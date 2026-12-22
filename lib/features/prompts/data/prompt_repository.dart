import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/relationships/entity_link_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';

/// Standard AI platform targets (plus support for custom target names).
abstract final class PromptPlatforms {
  static const String universal = 'universal';
  static const String chatgpt = 'chatgpt';
  static const String gemini = 'gemini';
  static const String claude = 'claude';

  static const List<String> builtIn = [
    universal,
    chatgpt,
    gemini,
    claude,
  ];

  static String label(String platform) {
    return switch (platform.toLowerCase()) {
      universal => 'Universal',
      chatgpt => 'ChatGPT',
      gemini => 'Gemini',
      claude => 'Claude',
      _ => platform,
    };
  }
}

/// Offline-first Prompt & Skill Library repository with immutable version
/// history (`prompt_versions`), duplication, favorites, archive, and Quick Note
/// promotion (Section 5G).
class PromptRepository {
  PromptRepository(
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

  Future<Prompt> createPrompt({
    required String title,
    String description = '',
    String purpose = '',
    String instructions = '',
    required String mainPrompt,
    String targetPlatform = PromptPlatforms.universal,
    String notes = '',
    bool isFavorite = false,
    String? sourceNoteId,
    DateTime? now,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Prompt title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final versionId = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final platform = targetPlatform.trim().isEmpty
        ? PromptPlatforms.universal
        : targetPlatform.trim();

    await _db.transaction(() async {
      await _db.into(_db.prompts).insert(
            PromptsCompanion.insert(
              id: id,
              title: trimmedTitle,
              description: Value(description.trim()),
              purpose: Value(purpose.trim()),
              instructions: Value(instructions.trim()),
              mainPrompt: Value(mainPrompt),
              targetPlatform: Value(platform),
              notes: Value(notes.trim()),
              isFavorite: Value(isFavorite),
              currentVersionNum: const Value(1),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );

      // Snapshot v1 in prompt_versions
      await _db.into(_db.promptVersions).insert(
            PromptVersionsCompanion.insert(
              id: versionId,
              promptId: id,
              versionNum: 1,
              mainPrompt: mainPrompt,
              instructions: Value(instructions.trim()),
              changeNote: const Value('Initial version'),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );

      if (sourceNoteId != null) {
        await _links.createLink(
          sourceType: 'note',
          sourceId: sourceNoteId,
          targetType: 'prompt',
          targetId: id,
          relationLabel: 'promoted_to_prompt',
          cardinality: RelationCardinality.manyToMany,
        );
      }

      await _search.upsertDocument(
        entityType: 'prompt',
        entityId: id,
        module: 'prompt_library',
        category: platform,
        itemDate: LocalDate.fromDateTime(ts.toLocal()).toIsoString(),
        title: trimmedTitle,
        body: '$description\n$purpose\n$instructions\n$mainPrompt'.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'prompts',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'title': trimmedTitle,
          'target_platform': platform,
          'current_version_num': 1,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'prompt_library',
        action: ActivityAction.create,
        entityType: 'prompt',
        entityId: id,
        summary: 'Created prompt "$trimmedTitle" ($platform)',
        now: ts,
      );
    });

    return (_db.select(_db.prompts)..where((t) => t.id.equals(id))).getSingle();
  }

  /// Updates a prompt and automatically appends an immutable [PromptVersion]
  /// snapshot whenever `mainPrompt` or `instructions` changes (Section 5G).
  Future<Prompt> updatePrompt({
    required String promptId,
    String? title,
    String? description,
    String? purpose,
    String? instructions,
    String? mainPrompt,
    String? targetPlatform,
    String? notes,
    String changeNote = 'Edited prompt',
    DateTime? now,
  }) async {
    final existing = await (_db.select(_db.prompts)
          ..where((t) => t.id.equals(promptId)))
        .getSingle();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final nextTitle =
        title?.trim().isNotEmpty == true ? title!.trim() : existing.title;
    final nextDesc = description?.trim() ?? existing.description;
    final nextPurpose = purpose?.trim() ?? existing.purpose;
    final nextInstructions = instructions?.trim() ?? existing.instructions;
    final nextMainPrompt = mainPrompt ?? existing.mainPrompt;
    final nextPlatform = targetPlatform?.trim().isNotEmpty == true
        ? targetPlatform!.trim()
        : existing.targetPlatform;
    final nextNotes = notes?.trim() ?? existing.notes;

    final bodyChanged = nextMainPrompt != existing.mainPrompt ||
        nextInstructions != existing.instructions;
    final nextVersionNum =
        bodyChanged ? existing.currentVersionNum + 1 : existing.currentVersionNum;
    final nextSyncVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.prompts)..where((t) => t.id.equals(promptId)))
          .write(
        PromptsCompanion(
          title: Value(nextTitle),
          description: Value(nextDesc),
          purpose: Value(nextPurpose),
          instructions: Value(nextInstructions),
          mainPrompt: Value(nextMainPrompt),
          targetPlatform: Value(nextPlatform),
          notes: Value(nextNotes),
          currentVersionNum: Value(nextVersionNum),
          updatedAt: Value(iso),
          syncVersion: Value(nextSyncVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );

      if (bodyChanged) {
        await _db.into(_db.promptVersions).insert(
              PromptVersionsCompanion.insert(
                id: IdGenerator.nextId(),
                promptId: promptId,
                versionNum: nextVersionNum,
                mainPrompt: nextMainPrompt,
                instructions: Value(nextInstructions),
                changeNote: Value(changeNote),
                createdAt: iso,
                updatedAt: iso,
                lastModifiedBy: Value(deviceId),
              ),
            );
      }

      await _search.upsertDocument(
        entityType: 'prompt',
        entityId: promptId,
        module: 'prompt_library',
        category: nextPlatform,
        title: nextTitle,
        body: '$nextDesc\n$nextPurpose\n$nextInstructions\n$nextMainPrompt',
        isArchived: existing.archivedAt != null,
      );
      await _syncJournal.recordMutation(
        tableName: 'prompts',
        entityId: promptId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextSyncVersion,
        changedFields: {
          'title': nextTitle,
          'current_version_num': nextVersionNum,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'prompt_library',
        action: ActivityAction.edit,
        entityType: 'prompt',
        entityId: promptId,
        summary: bodyChanged
            ? 'Saved v$nextVersionNum of prompt "$nextTitle"'
            : 'Updated prompt "$nextTitle"',
        now: ts,
      );
    });

    return (_db.select(_db.prompts)..where((t) => t.id.equals(promptId)))
        .getSingle();
  }

  /// Restores a prior version snapshot non-destructively by creating a new
  /// latest version containing the restored prompt text.
  Future<Prompt> restoreVersion({
    required String promptId,
    required PromptVersion version,
  }) {
    return updatePrompt(
      promptId: promptId,
      mainPrompt: version.mainPrompt,
      instructions: version.instructions,
      changeNote: 'Restored from v${version.versionNum}',
    );
  }

  Future<Prompt> duplicatePrompt(Prompt original) {
    return createPrompt(
      title: '${original.title} (Copy)',
      description: original.description,
      purpose: original.purpose,
      instructions: original.instructions,
      mainPrompt: original.mainPrompt,
      targetPlatform: original.targetPlatform,
      notes: original.notes,
    );
  }

  Future<void> toggleFavorite(String promptId) async {
    final existing = await (_db.select(_db.prompts)
          ..where((t) => t.id.equals(promptId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.prompts)..where((t) => t.id.equals(promptId))).write(
      PromptsCompanion(
        isFavorite: Value(!existing.isFavorite),
        updatedAt: Value(iso),
      ),
    );
  }

  Future<void> archivePrompt(String promptId, {bool archive = true}) async {
    final existing = await (_db.select(_db.prompts)
          ..where((t) => t.id.equals(promptId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.prompts)..where((t) => t.id.equals(promptId)))
          .write(
        PromptsCompanion(
          archivedAt: Value(archive ? iso : null),
          updatedAt: Value(iso),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'prompt',
        entityId: promptId,
        isArchived: archive,
      );
      await _activityLog.record(
        module: 'prompt_library',
        action: archive ? ActivityAction.archive : ActivityAction.restore,
        entityType: 'prompt',
        entityId: promptId,
        summary: '${archive ? 'Archived' : 'Restored'} prompt "${existing.title}"',
      );
    });
  }

  Future<void> moveToTrash(String promptId) async {
    final existing = await (_db.select(_db.prompts)
          ..where((t) => t.id.equals(promptId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.prompts)..where((t) => t.id.equals(promptId)))
          .write(
        PromptsCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
      );
      await _search.removeDocument(entityType: 'prompt', entityId: promptId);
      await _activityLog.record(
        module: 'prompt_library',
        action: ActivityAction.delete,
        entityType: 'prompt',
        entityId: promptId,
        summary: 'Moved prompt "${existing.title}" to Trash',
      );
    });
  }

  Stream<List<PromptVersion>> watchVersions(String promptId) {
    return watchTables(_db, [_db.promptVersions], () {
      return (_db.select(_db.promptVersions)
            ..where((t) => t.promptId.equals(promptId) & t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.versionNum)]))
          .get();
    });
  }

  Stream<List<Prompt>> watchPrompts({
    String? platform,
    bool favoritesOnly = false,
    bool archivedOnly = false,
    String searchQuery = '',
  }) {
    return watchTables(_db, [_db.prompts], () async {
      final rows = await (_db.select(_db.prompts)
            ..where((t) {
              var expr = t.deletedAt.isNull() &
                  (archivedOnly
                      ? t.archivedAt.isNotNull()
                      : t.archivedAt.isNull());
              if (platform != null && platform.isNotEmpty) {
                expr = expr & t.targetPlatform.equals(platform);
              }
              if (favoritesOnly) {
                expr = expr & t.isFavorite.equals(true);
              }
              return expr;
            })
            ..orderBy([
              (t) => OrderingTerm.desc(t.isFavorite),
              (t) => OrderingTerm.desc(t.updatedAt),
            ]))
          .get();

      final needle = searchQuery.trim().toLowerCase();
      if (needle.isEmpty) return rows;
      return rows
          .where(
            (p) =>
                p.title.toLowerCase().contains(needle) ||
                p.description.toLowerCase().contains(needle) ||
                p.purpose.toLowerCase().contains(needle) ||
                p.mainPrompt.toLowerCase().contains(needle) ||
                p.targetPlatform.toLowerCase().contains(needle),
          )
          .toList();
    });
  }
}
