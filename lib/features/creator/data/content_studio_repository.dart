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

/// Enriched Title row paired with its dynamic Channel.
class ContentTitleWithChannel {
  const ContentTitleWithChannel({
    required this.title,
    required this.channel,
  });

  final ContentTitle title;
  final Channel channel;

  List<String> get referenceLinks {
    try {
      final decoded = jsonDecode(title.referenceLinksJson);
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return const [];
  }
}

/// Enriched Script / Content Library item paired with Channel, Stage, and Title.
class ContentScriptWithMeta {
  const ContentScriptWithMeta({
    required this.script,
    required this.channel,
    this.stage,
    this.linkedTitle,
  });

  final ContentScript script;
  final Channel channel;
  final ContentPipelineStage? stage;
  final ContentTitle? linkedTitle;

  bool get isScriptComplete => script.scriptStatus == 'complete';
  bool get isVideoPublished =>
      script.videoStatus == 'published' || script.publishedAt != null;

  /// Active Content Library shows completed scripts whose video is not yet
  /// published or archived (Section 5E).
  bool get isInActiveContentLibrary =>
      isScriptComplete && !isVideoPublished && script.archivedAt == null;

  /// Archive Content Library holds published or archived completed videos.
  bool get isInArchivedContentLibrary =>
      isVideoPublished || script.archivedAt != null;

  List<String> get referenceUrls {
    try {
      final decoded = jsonDecode(script.referenceUrlsJson);
      if (decoded is List) return decoded.map((e) => e.toString()).toList();
    } catch (_) {}
    return const [];
  }
}

/// Offline-first repository for Dynamic Channels, Configurable Production
/// Pipeline, Titles, Scripts, and Active/Archive Content Library (Section 5E).
class ContentStudioRepository {
  ContentStudioRepository(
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

  // ---------------------------------------------------------------------------
  // Dynamic Channels (Zero Hardcoded Channels)
  // ---------------------------------------------------------------------------

  Future<Channel> createChannel({
    required String name,
    String handle = '',
    String description = '',
    String niche = '',
    String accentColor = '#007AFF',
    DateTime? now,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Channel name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final existing = await (_db.select(_db.channels)
          ..where((t) => t.deletedAt.isNull()))
        .get();

    await _db.transaction(() async {
      await _db.into(_db.channels).insert(
            ChannelsCompanion.insert(
              id: id,
              name: trimmed,
              handle: Value(handle.trim()),
              description: Value(description.trim()),
              niche: Value(niche.trim()),
              accentColor: Value(accentColor),
              sortOrder: Value(existing.length),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _search.upsertDocument(
        entityType: 'channel',
        entityId: id,
        module: 'content_studio',
        category: niche.trim().isEmpty ? 'channel' : niche.trim(),
        title: trimmed,
        body: '$handle $description $niche'.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'channels',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'niche': niche.trim()},
        now: ts,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: ActivityAction.create,
        entityType: 'channel',
        entityId: id,
        summary: 'Created channel "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.channels)..where((t) => t.id.equals(id))).getSingle();
  }

  Future<void> updateChannel({
    required String channelId,
    String? name,
    String? handle,
    String? description,
    String? niche,
    String? accentColor,
  }) async {
    final existing = await (_db.select(_db.channels)
          ..where((t) => t.id.equals(channelId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;
    final nextName = name?.trim().isNotEmpty == true ? name!.trim() : existing.name;

    await _db.transaction(() async {
      await (_db.update(_db.channels)..where((t) => t.id.equals(channelId)))
          .write(
        ChannelsCompanion(
          name: Value(nextName),
          handle: handle != null ? Value(handle.trim()) : const Value.absent(),
          description: description != null
              ? Value(description.trim())
              : const Value.absent(),
          niche: niche != null ? Value(niche.trim()) : const Value.absent(),
          accentColor:
              accentColor != null ? Value(accentColor) : const Value.absent(),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.upsertDocument(
        entityType: 'channel',
        entityId: channelId,
        module: 'content_studio',
        category: (niche ?? existing.niche).trim(),
        title: nextName,
        body: '${handle ?? existing.handle} ${description ?? existing.description}',
      );
      await _syncJournal.recordMutation(
        tableName: 'channels',
        entityId: channelId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'name': nextName},
      );
    });
  }

  Future<void> archiveChannel(String channelId, {bool archive = true}) async {
    final existing = await (_db.select(_db.channels)
          ..where((t) => t.id.equals(channelId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.channels)..where((t) => t.id.equals(channelId)))
          .write(
        ChannelsCompanion(
          archivedAt: Value(archive ? iso : null),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'channel',
        entityId: channelId,
        isArchived: archive,
      );
      await _syncJournal.recordMutation(
        tableName: 'channels',
        entityId: channelId,
        op: archive ? SyncOp.archive : SyncOp.restore,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'archived_at': archive ? iso : null},
      );
      await _activityLog.record(
        module: 'content_studio',
        action: archive ? ActivityAction.archive : ActivityAction.restore,
        entityType: 'channel',
        entityId: channelId,
        summary: '${archive ? 'Archived' : 'Restored'} channel "${existing.name}"',
      );
    });
  }

  Stream<List<Channel>> watchChannels({bool includeArchived = false}) {
    return watchTables(_db, [_db.channels], () {
      return (_db.select(_db.channels)
            ..where((t) {
              var expr = t.deletedAt.isNull();
              if (!includeArchived) {
                expr = expr & t.archivedAt.isNull();
              }
              return expr;
            })
            ..orderBy([
              (t) => OrderingTerm.asc(t.sortOrder),
              (t) => OrderingTerm.asc(t.name),
            ]))
          .get();
    });
  }

  // ---------------------------------------------------------------------------
  // Configurable Production Pipeline Stages
  // ---------------------------------------------------------------------------

  Stream<List<ContentPipelineStage>> watchPipelineStages() {
    return watchTables(_db, [_db.contentPipelineStages], () {
      return (_db.select(_db.contentPipelineStages)
            ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();
    });
  }

  Future<ContentPipelineStage> addPipelineStage({
    required String name,
    bool isTerminalPublished = false,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Stage name cannot be empty.');
    }
    final stages = await (_db.select(_db.contentPipelineStages)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
    final id = IdGenerator.nextId();
    final slug = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.contentPipelineStages).insert(
            ContentPipelineStagesCompanion.insert(
              id: id,
              name: trimmed,
              stageKey: slug.isEmpty ? 'stage_$id' : slug,
              sortOrder: Value(stages.length),
              isTerminalPublished: Value(isTerminalPublished),
              isBuiltIn: const Value(false),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'content_pipeline_stages',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'sort_order': stages.length},
      );
    });

    return (_db.select(_db.contentPipelineStages)
          ..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> renamePipelineStage(String stageId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.contentPipelineStages)
          ..where((t) => t.id.equals(stageId)))
        .write(
      ContentPipelineStagesCompanion(
        name: Value(trimmed),
        updatedAt: Value(iso),
      ),
    );
  }

  Future<void> reorderPipelineStage(String stageId, int delta) async {
    final all = await (_db.select(_db.contentPipelineStages)
          ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
    final idx = all.indexWhere((s) => s.id == stageId);
    if (idx == -1) return;
    final targetIdx = (idx + delta).clamp(0, all.length - 1);
    if (targetIdx == idx) return;

    final list = List<ContentPipelineStage>.from(all);
    final moved = list.removeAt(idx);
    list.insert(targetIdx, moved);

    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      for (var i = 0; i < list.length; i++) {
        await (_db.update(_db.contentPipelineStages)
              ..where((t) => t.id.equals(list[i].id)))
            .write(
          ContentPipelineStagesCompanion(
            sortOrder: Value(i),
            updatedAt: Value(iso),
          ),
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Titles Section
  // ---------------------------------------------------------------------------

  Future<ContentTitle> createTitle({
    required String channelId,
    required String title,
    String priority = 'medium',
    String category = 'general',
    String status = 'idea',
    List<String> referenceLinks = const [],
    String notesSummary = '',
    String? sourceNoteId,
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Video title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.contentTitles).insert(
            ContentTitlesCompanion.insert(
              id: id,
              channelId: channelId,
              title: trimmed,
              priority: Value(priority),
              category: Value(category.trim()),
              status: Value(status),
              referenceLinksJson: Value(jsonEncode(referenceLinks)),
              notesSummary: Value(notesSummary.trim()),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      if (sourceNoteId != null) {
        await _links.createLink(
          sourceType: 'note',
          sourceId: sourceNoteId,
          targetType: 'content_title',
          targetId: id,
          relationLabel: 'promoted_to_title',
          cardinality: RelationCardinality.manyToMany,
        );
      }
      await _search.upsertDocument(
        entityType: 'content_title',
        entityId: id,
        module: 'content_studio',
        category: category.trim(),
        itemDate: LocalDate.fromDateTime(ts.toLocal()).toIsoString(),
        title: trimmed,
        body: notesSummary.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'content_titles',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'channel_id': channelId,
          'title': trimmed,
          'status': status,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: ActivityAction.create,
        entityType: 'content_title',
        entityId: id,
        summary: 'Added video title "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.contentTitles)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> updateTitle({
    required String titleId,
    String? title,
    String? channelId,
    String? priority,
    String? status,
    bool? isScriptDone,
    String? notesSummary,
  }) async {
    final existing = await (_db.select(_db.contentTitles)
          ..where((t) => t.id.equals(titleId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.contentTitles)..where((t) => t.id.equals(titleId)))
          .write(
        ContentTitlesCompanion(
          title: title != null ? Value(title.trim()) : const Value.absent(),
          channelId:
              channelId != null ? Value(channelId) : const Value.absent(),
          priority: priority != null ? Value(priority) : const Value.absent(),
          status: status != null ? Value(status) : const Value.absent(),
          isScriptDone: isScriptDone != null
              ? Value(isScriptDone)
              : const Value.absent(),
          notesSummary: notesSummary != null
              ? Value(notesSummary.trim())
              : const Value.absent(),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _search.upsertDocument(
        entityType: 'content_title',
        entityId: titleId,
        module: 'content_studio',
        category: existing.category,
        title: title?.trim() ?? existing.title,
        body: notesSummary?.trim() ?? existing.notesSummary,
      );
      await _syncJournal.recordMutation(
        tableName: 'content_titles',
        entityId: titleId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {
          'title': ?title?.trim(),
          'is_script_done': ?isScriptDone,
          'status': ?status,
        },
      );
    });
  }

  Future<void> archiveTitle(String titleId, {bool archive = true}) async {
    final existing = await (_db.select(_db.contentTitles)
          ..where((t) => t.id.equals(titleId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.contentTitles)..where((t) => t.id.equals(titleId)))
          .write(
        ContentTitlesCompanion(
          archivedAt: Value(archive ? iso : null),
          updatedAt: Value(iso),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'content_title',
        entityId: titleId,
        isArchived: archive,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: archive ? ActivityAction.archive : ActivityAction.restore,
        entityType: 'content_title',
        entityId: titleId,
        summary: '${archive ? 'Archived' : 'Restored'} title "${existing.title}"',
      );
    });
  }

  Future<void> moveTitleToTrash(String titleId) async {
    final existing = await (_db.select(_db.contentTitles)
          ..where((t) => t.id.equals(titleId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.contentTitles)..where((t) => t.id.equals(titleId)))
          .write(
        ContentTitlesCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
      );
      await _search.removeDocument(
        entityType: 'content_title',
        entityId: titleId,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: ActivityAction.delete,
        entityType: 'content_title',
        entityId: titleId,
        summary: 'Moved title "${existing.title}" to Trash',
      );
    });
  }

  Stream<List<ContentTitleWithChannel>> watchTitles({
    String? channelId,
    bool archivedOnly = false,
  }) {
    return watchTables(_db, [_db.contentTitles, _db.channels], () async {
      final titles = await (_db.select(_db.contentTitles)
            ..where((t) {
              var expr = t.deletedAt.isNull() &
                  (archivedOnly
                      ? t.archivedAt.isNotNull()
                      : t.archivedAt.isNull());
              if (channelId != null && channelId.isNotEmpty) {
                expr = expr & t.channelId.equals(channelId);
              }
              return expr;
            })
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();
      if (titles.isEmpty) return const <ContentTitleWithChannel>[];

      final channels = await _db.select(_db.channels).get();
      final channelMap = {for (final c in channels) c.id: c};
      return [
        for (final t in titles)
          if (channelMap.containsKey(t.channelId))
            ContentTitleWithChannel(title: t, channel: channelMap[t.channelId]!),
      ];
    });
  }

  // ---------------------------------------------------------------------------
  // Scripts & Active / Archive Content Library
  // ---------------------------------------------------------------------------

  Future<ContentScript> createScript({
    required String channelId,
    required String scriptTitle,
    String? linkedTitleId,
    String priority = 'medium',
    String scriptStatus = 'draft',
    String? pipelineStageId,
    String bodyMarkdown = '',
    List<String> referenceUrls = const [],
    String sourceDescriptions = '',
    String? sourceNoteId,
    DateTime? now,
  }) async {
    final trimmed = scriptTitle.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(
        scriptTitle,
        'scriptTitle',
        'Script title cannot be empty.',
      );
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final resolvedStageId = pipelineStageId ?? 'stage_script';

    await _db.transaction(() async {
      await _db.into(_db.contentScripts).insert(
            ContentScriptsCompanion.insert(
              id: id,
              channelId: channelId,
              titleId: Value(linkedTitleId),
              scriptTitle: trimmed,
              priority: Value(priority),
              scriptStatus: Value(scriptStatus),
              pipelineStageId: Value(resolvedStageId),
              bodyMarkdown: Value(bodyMarkdown),
              referenceUrlsJson: Value(jsonEncode(referenceUrls)),
              sourceDescriptions: Value(sourceDescriptions.trim()),
              videoStatus: const Value('not_started'),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );

      // Sync linked Title's isScriptDone if created directly as complete
      if (linkedTitleId != null && scriptStatus == 'complete') {
        await (_db.update(_db.contentTitles)
              ..where((t) => t.id.equals(linkedTitleId)))
            .write(
          ContentTitlesCompanion(
            isScriptDone: const Value(true),
            status: const Value('scripted'),
            updatedAt: Value(iso),
          ),
        );
      }

      if (sourceNoteId != null) {
        await _links.createLink(
          sourceType: 'note',
          sourceId: sourceNoteId,
          targetType: 'content_script',
          targetId: id,
          relationLabel: 'promoted_to_script',
          cardinality: RelationCardinality.manyToMany,
        );
      }

      await _search.upsertDocument(
        entityType: 'content_script',
        entityId: id,
        module: 'content_studio',
        category: scriptStatus,
        itemDate: LocalDate.fromDateTime(ts.toLocal()).toIsoString(),
        title: trimmed,
        body: '$bodyMarkdown\n$sourceDescriptions'.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'content_scripts',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'channel_id': channelId,
          'script_title': trimmed,
          'script_status': scriptStatus,
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: ActivityAction.create,
        entityType: 'content_script',
        entityId: id,
        summary: 'Created script "$trimmed"',
        now: ts,
      );
    });

    return (_db.select(_db.contentScripts)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> updateScript({
    required String scriptId,
    String? scriptTitle,
    String? channelId,
    String? priority,
    String? scriptStatus,
    String? pipelineStageId,
    String? bodyMarkdown,
    List<String>? referenceUrls,
    String? sourceDescriptions,
    String? videoStatus,
  }) async {
    final existing = await (_db.select(_db.contentScripts)
          ..where((t) => t.id.equals(scriptId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    final nextScriptStatus = scriptStatus ?? existing.scriptStatus;
    final nextVideoStatus = videoStatus ?? existing.videoStatus;
    final isPublishingNow =
        nextVideoStatus == 'published' && existing.publishedAt == null;

    await _db.transaction(() async {
      await (_db.update(_db.contentScripts)..where((t) => t.id.equals(scriptId)))
          .write(
        ContentScriptsCompanion(
          scriptTitle: scriptTitle != null
              ? Value(scriptTitle.trim())
              : const Value.absent(),
          channelId:
              channelId != null ? Value(channelId) : const Value.absent(),
          priority: priority != null ? Value(priority) : const Value.absent(),
          scriptStatus: Value(nextScriptStatus),
          pipelineStageId: isPublishingNow
              ? const Value('stage_published')
              : (pipelineStageId != null
                  ? Value(pipelineStageId)
                  : const Value.absent()),
          bodyMarkdown: bodyMarkdown != null
              ? Value(bodyMarkdown)
              : const Value.absent(),
          referenceUrlsJson: referenceUrls != null
              ? Value(jsonEncode(referenceUrls))
              : const Value.absent(),
          sourceDescriptions: sourceDescriptions != null
              ? Value(sourceDescriptions.trim())
              : const Value.absent(),
          videoStatus: Value(nextVideoStatus),
          publishedAt: isPublishingNow ? Value(iso) : const Value.absent(),
          archivedAt: isPublishingNow ? Value(iso) : const Value.absent(),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );

      // Keep linked Title's isScriptDone synchronized
      if (existing.titleId != null && scriptStatus != null) {
        await (_db.update(_db.contentTitles)
              ..where((t) => t.id.equals(existing.titleId!)))
            .write(
          ContentTitlesCompanion(
            isScriptDone: Value(scriptStatus == 'complete'),
            updatedAt: Value(iso),
          ),
        );
      }

      await _search.upsertDocument(
        entityType: 'content_script',
        entityId: scriptId,
        module: 'content_studio',
        category: nextVideoStatus == 'published' ? 'published' : nextScriptStatus,
        title: scriptTitle?.trim() ?? existing.scriptTitle,
        body:
            '${bodyMarkdown ?? existing.bodyMarkdown}\n${sourceDescriptions ?? existing.sourceDescriptions}'
                .trim(),
        isArchived: isPublishingNow || existing.archivedAt != null,
      );
      await _syncJournal.recordMutation(
        tableName: 'content_scripts',
        entityId: scriptId,
        op: isPublishingNow ? SyncOp.archive : SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {
          'script_status': nextScriptStatus,
          'video_status': nextVideoStatus,
        },
      );
      await _activityLog.record(
        module: 'content_studio',
        action: isPublishingNow ? ActivityAction.archive : ActivityAction.edit,
        entityType: 'content_script',
        entityId: scriptId,
        summary: isPublishingNow
            ? 'Published video "${scriptTitle ?? existing.scriptTitle}" → Archive Content Library'
            : 'Updated script "${scriptTitle ?? existing.scriptTitle}"',
      );
    });
  }

  /// Marks a completed script's video as published and moves it automatically
  /// from Active Content Library into Archive Content Library (Section 5E).
  Future<void> markVideoPublished(String scriptId) {
    return updateScript(
      scriptId: scriptId,
      scriptStatus: 'complete',
      videoStatus: 'published',
    );
  }

  /// Restores a published/archived video back into the Active Content Library.
  Future<void> restoreToActiveLibrary(String scriptId) async {
    final existing = await (_db.select(_db.contentScripts)
          ..where((t) => t.id.equals(scriptId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.contentScripts)..where((t) => t.id.equals(scriptId)))
          .write(
        ContentScriptsCompanion(
          videoStatus: const Value('in_production'),
          publishedAt: const Value(null),
          archivedAt: const Value(null),
          pipelineStageId: const Value('stage_editing'),
          updatedAt: Value(iso),
        ),
      );
      await _search.updateArchiveState(
        entityType: 'content_script',
        entityId: scriptId,
        isArchived: false,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: ActivityAction.restore,
        entityType: 'content_script',
        entityId: scriptId,
        summary:
            'Restored "${existing.scriptTitle}" to Active Content Library',
      );
    });
  }

  Future<void> moveScriptToTrash(String scriptId) async {
    final existing = await (_db.select(_db.contentScripts)
          ..where((t) => t.id.equals(scriptId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.contentScripts)..where((t) => t.id.equals(scriptId)))
          .write(
        ContentScriptsCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
      );
      await _search.removeDocument(
        entityType: 'content_script',
        entityId: scriptId,
      );
      await _activityLog.record(
        module: 'content_studio',
        action: ActivityAction.delete,
        entityType: 'content_script',
        entityId: scriptId,
        summary: 'Moved script "${existing.scriptTitle}" to Trash',
      );
    });
  }

  Stream<List<ContentScriptWithMeta>> watchScripts({String? channelId}) {
    return watchTables(
      _db,
      [
        _db.contentScripts,
        _db.channels,
        _db.contentPipelineStages,
        _db.contentTitles,
      ],
      () async {
        final scripts = await (_db.select(_db.contentScripts)
              ..where((t) {
                var expr = t.deletedAt.isNull();
                if (channelId != null && channelId.isNotEmpty) {
                  expr = expr & t.channelId.equals(channelId);
                }
                return expr;
              })
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
            .get();
        if (scripts.isEmpty) return const <ContentScriptWithMeta>[];

        final channels = await _db.select(_db.channels).get();
        final stages = await _db.select(_db.contentPipelineStages).get();
        final titles = await _db.select(_db.contentTitles).get();

        final channelMap = {for (final c in channels) c.id: c};
        final stageMap = {for (final s in stages) s.id: s};
        final titleMap = {for (final t in titles) t.id: t};

        return [
          for (final s in scripts)
            if (channelMap.containsKey(s.channelId))
              ContentScriptWithMeta(
                script: s,
                channel: channelMap[s.channelId]!,
                stage:
                    s.pipelineStageId != null ? stageMap[s.pipelineStageId] : null,
                linkedTitle: s.titleId != null ? titleMap[s.titleId] : null,
              ),
        ];
      },
    );
  }
}
