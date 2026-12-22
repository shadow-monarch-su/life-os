import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/providers/core_providers.dart';
import '../../core/services/attachments/attachment_service.dart';
import '../notes/data/note_repository.dart';
import '../productivity/productivity_providers.dart';
import '../prompts/data/prompt_repository.dart';
import 'data/content_studio_repository.dart';

final attachmentServiceProvider = Provider<AttachmentService>((ref) {
  return AttachmentService(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final contentStudioRepositoryProvider =
    Provider<ContentStudioRepository>((ref) {
  return ContentStudioRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(entityLinkServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final promptRepositoryProvider = Provider<PromptRepository>((ref) {
  return PromptRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(entityLinkServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

// -----------------------------------------------------------------------------
// Live Streams for Creator Modules
// -----------------------------------------------------------------------------

final activeChannelsProvider = StreamProvider<List<Channel>>((ref) {
  return ref.watch(contentStudioRepositoryProvider).watchChannels();
});

final allChannelsProvider = StreamProvider<List<Channel>>((ref) {
  return ref
      .watch(contentStudioRepositoryProvider)
      .watchChannels(includeArchived: true);
});

final pipelineStagesProvider =
    StreamProvider<List<ContentPipelineStage>>((ref) {
  return ref.watch(contentStudioRepositoryProvider).watchPipelineStages();
});

final allContentScriptsProvider =
    StreamProvider<List<ContentScriptWithMeta>>((ref) {
  return ref.watch(contentStudioRepositoryProvider).watchScripts();
});

final routedTitleNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref
      .watch(noteRepositoryProvider)
      .watchByDestination(NoteDestination.title);
});

final routedScriptNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref
      .watch(noteRepositoryProvider)
      .watchByDestination(NoteDestination.script);
});

final routedPromptNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref
      .watch(noteRepositoryProvider)
      .watchByDestination(NoteDestination.prompt);
});
