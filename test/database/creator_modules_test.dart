import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/services/activity/activity_log_service.dart';
import 'package:life_os/core/services/attachments/attachment_service.dart';
import 'package:life_os/core/services/relationships/entity_link_service.dart';
import 'package:life_os/core/services/search/global_search_service.dart';
import 'package:life_os/core/services/sync/sync_journal_service.dart';
import 'package:life_os/core/services/tags/tags_service.dart';
import 'package:life_os/features/creator/data/content_studio_repository.dart';
import 'package:life_os/features/notes/data/note_repository.dart';
import 'package:life_os/features/prompts/data/prompt_repository.dart';

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late ContentStudioRepository studioRepo;
  late PromptRepository promptRepo;
  late NoteRepository noteRepo;
  late AttachmentService attachmentService;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('life_os_phase6_');
    final search = GlobalSearchService(db);
    final sync = SyncJournalService(db);
    final activity = ActivityLogService(db);
    final links = EntityLinkService(db, sync);
    final tags = TagsService(db, sync, activity);

    studioRepo = ContentStudioRepository(db, search, links, sync, activity);
    promptRepo = PromptRepository(db, search, links, sync, activity);
    noteRepo = NoteRepository(db, search, tags, links, sync, activity);
    attachmentService = AttachmentService(
      db,
      sync,
      activity,
      rootDirectoryProvider: () async => tempDir,
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('Content Studio (Section 5E)', () {
    test(
        'Dynamic channels, Titles, Scripts, Active Content Library, Published Archive, and Pipeline customization',
        () async {
      // Zero hardcoded channels on fresh database
      final initialChannels = await studioRepo.watchChannels().first;
      expect(initialChannels, isEmpty);

      final ch1 = await studioRepo.createChannel(
        name: 'Channel Alpha',
        handle: '@alpha',
        niche: 'Tech',
      );
      final ch2 = await studioRepo.createChannel(
        name: 'Channel Beta',
        handle: '@beta',
        niche: 'Cinema',
      );

      final allActive = await studioRepo.watchChannels().first;
      expect(allActive.map((c) => c.name), ['Channel Alpha', 'Channel Beta']);

      // Add titles across channels & filter dynamically
      final title1 = await studioRepo.createTitle(
        channelId: ch1.id,
        title: 'Why Offline Apps Win',
        priority: 'high',
      );
      await studioRepo.createTitle(
        channelId: ch2.id,
        title: 'Lighting Breakdown',
      );

      final ch1Titles = await studioRepo.watchTitles(channelId: ch1.id).first;
      expect(ch1Titles.length, 1);
      expect(ch1Titles.first.title.title, 'Why Offline Apps Win');

      // Create draft script linked to title1 -> NOT yet in Active Content Library
      final script = await studioRepo.createScript(
        channelId: ch1.id,
        linkedTitleId: title1.id,
        scriptTitle: 'Why Offline Apps Win — Full Script',
        scriptStatus: 'draft',
        bodyMarkdown: '# Cold Open\nHook line.',
      );

      var scripts = await studioRepo.watchScripts().first;
      expect(scripts.single.isInActiveContentLibrary, isFalse);

      // Mark script complete -> automatically enters Active Content Library & marks title scripted
      await studioRepo.updateScript(
        scriptId: script.id,
        scriptStatus: 'complete',
      );
      scripts = await studioRepo.watchScripts().first;
      expect(scripts.single.isInActiveContentLibrary, isTrue);
      expect(scripts.single.isInArchivedContentLibrary, isFalse);

      final updatedTitle = (await studioRepo.watchTitles().first)
          .firstWhere((t) => t.title.id == title1.id);
      expect(updatedTitle.title.isScriptDone, isTrue);

      // Mark video Published -> automatically moves to Archive Content Library
      await studioRepo.markVideoPublished(script.id);
      scripts = await studioRepo.watchScripts().first;
      expect(scripts.single.isInActiveContentLibrary, isFalse);
      expect(scripts.single.isInArchivedContentLibrary, isTrue);
      expect(scripts.single.isVideoPublished, isTrue);

      // Restore back to Active Content Library
      await studioRepo.restoreToActiveLibrary(script.id);
      scripts = await studioRepo.watchScripts().first;
      expect(scripts.single.isInActiveContentLibrary, isTrue);

      // Configurable Pipeline: add & reorder custom stage
      final customStage = await studioRepo.addPipelineStage(name: 'Color Grade');
      final stagesBefore = await studioRepo.watchPipelineStages().first;
      expect(stagesBefore.last.id, customStage.id);
      await studioRepo.reorderPipelineStage(customStage.id, -2);
      final stagesAfter = await studioRepo.watchPipelineStages().first;
      expect(
        stagesAfter.indexWhere((s) => s.id == customStage.id),
        stagesBefore.length - 3,
      );
    });
  });

  group('Prompt Library, Version History, Attachments & Quick Note Routing (Section 5G)', () {
    test(
        'Prompt version snapshots, non-destructive restore, duplicate, attachment deduplication, and Quick Note routing',
        () async {
      final prompt = await promptRepo.createPrompt(
        title: 'YouTube Retention Hook Writer',
        purpose: 'Generate 5 cold-open hooks',
        instructions: 'Pass topic + target audience',
        mainPrompt: 'Write 5 hooks under 12 words.',
        targetPlatform: PromptPlatforms.claude,
      );
      expect(prompt.currentVersionNum, 1);

      // Edit prompt body -> creates v2 snapshot
      final v2Prompt = await promptRepo.updatePrompt(
        promptId: prompt.id,
        mainPrompt: 'Write 7 curiosity-gap hooks under 10 words.',
        changeNote: 'Increased hook count & tightened length',
      );
      expect(v2Prompt.currentVersionNum, 2);

      var versions = await promptRepo.watchVersions(prompt.id).first;
      expect(versions.length, 2);
      expect(versions.first.versionNum, 2);
      expect(versions.last.versionNum, 1);

      // Restore v1 non-destructively -> creates v3 with v1 text
      final v3Prompt = await promptRepo.restoreVersion(
        promptId: prompt.id,
        version: versions.last,
      );
      expect(v3Prompt.currentVersionNum, 3);
      expect(v3Prompt.mainPrompt, 'Write 5 hooks under 12 words.');
      versions = await promptRepo.watchVersions(prompt.id).first;
      expect(versions.length, 3);

      // Duplicate prompt
      final copy = await promptRepo.duplicatePrompt(v3Prompt);
      expect(copy.title, 'YouTube Retention Hook Writer (Copy)');

      // Content-addressed local attachments with SHA-256 deduplication
      final att1 = await attachmentService.saveBytes(
        entityType: 'prompt',
        entityId: prompt.id,
        fileName: 'guide.md',
        bytes: utf8.encode('# Style Guide\nAlways open with visual proof.'),
      );
      final att2 = await attachmentService.saveBytes(
        entityType: 'prompt',
        entityId: copy.id,
        fileName: 'guide-copy.md',
        bytes: utf8.encode('# Style Guide\nAlways open with visual proof.'),
      );
      expect(att1.sha256, att2.sha256);
      expect(att1.localRelPath, att2.localRelPath);
      final diskFile = await attachmentService.resolveFile(att1);
      expect(await diskFile.exists(), isTrue);

      // Quick Note routed to Prompt appears in watchByDestination(prompt) AND Central Notes
      final note = await noteRepo.createNote(
        title: 'Thumbnail CTR Critique Prompt',
        bodyMarkdown: 'Rate contrast, face emotion, and readability 1-10.',
        destination: NoteDestination.prompt,
      );
      final promptNotes =
          await noteRepo.watchByDestination(NoteDestination.prompt).first;
      expect(promptNotes.any((n) => n.id == note.id), isTrue);
    });
  });
}
