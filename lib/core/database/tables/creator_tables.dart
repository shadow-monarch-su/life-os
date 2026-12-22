import 'package:drift/drift.dart';

import 'entity_mixins.dart';

// -----------------------------------------------------------------------------
// Content Studio (Dynamic Channels, Configurable Pipeline, Titles, Scripts)
// -----------------------------------------------------------------------------

/// User-defined YouTube / content channels. Never hardcoded.
class Channels extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get handle => text().withDefault(const Constant(''))();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get niche => text().withDefault(const Constant(''))();
  TextColumn get accentColor => text().withDefault(const Constant('#007AFF'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Configurable content production workflow stages.
class ContentPipelineStages extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get stageKey => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isTerminalPublished =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get isBuiltIn => boolean().withDefault(const Constant(true))();
}

/// Video title ideas categorized dynamically by channel.
class ContentTitles extends Table with SyncableEntityColumns {
  TextColumn get channelId =>
      text().references(Channels, #id, onDelete: KeyAction.restrict)();
  TextColumn get title => text()();
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get category => text().withDefault(const Constant('general'))();
  TextColumn get status => text().withDefault(const Constant('idea'))();
  BoolColumn get isScriptDone => boolean().withDefault(const Constant(false))();
  TextColumn get referenceLinksJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get notesSummary => text().withDefault(const Constant(''))();
}

/// Scripts & active Content Library items progressing through the pipeline.
class ContentScripts extends Table with SyncableEntityColumns {
  TextColumn get channelId =>
      text().references(Channels, #id, onDelete: KeyAction.restrict)();
  TextColumn get titleId => text()
      .nullable()
      .references(ContentTitles, #id, onDelete: KeyAction.setNull)();
  TextColumn get scriptTitle => text()();
  TextColumn get priority => text().withDefault(const Constant('medium'))();
  TextColumn get scriptStatus => text().withDefault(const Constant('draft'))();
  TextColumn get pipelineStageId => text()
      .nullable()
      .references(ContentPipelineStages, #id, onDelete: KeyAction.setNull)();
  TextColumn get bodyMarkdown => text().withDefault(const Constant(''))();
  TextColumn get referenceUrlsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get sourceDescriptions => text().withDefault(const Constant(''))();
  TextColumn get videoStatus =>
      text().withDefault(const Constant('not_started'))();
  TextColumn get publishedAt => text().nullable()();
}

// -----------------------------------------------------------------------------
// Prompt Library & Version History
// -----------------------------------------------------------------------------

/// AI prompts and reusable skills library.
class Prompts extends Table with SyncableEntityColumns {
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get purpose => text().withDefault(const Constant(''))();
  TextColumn get instructions => text().withDefault(const Constant(''))();
  TextColumn get mainPrompt => text().withDefault(const Constant(''))();
  TextColumn get targetPlatform =>
      text().withDefault(const Constant('universal'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get currentVersionNum =>
      integer().withDefault(const Constant(1))();
}

/// Immutable historical snapshots of prompt revisions.
class PromptVersions extends Table with SyncableEntityColumns {
  TextColumn get promptId =>
      text().references(Prompts, #id, onDelete: KeyAction.cascade)();
  IntColumn get versionNum => integer()();
  TextColumn get mainPrompt => text()();
  TextColumn get instructions => text().withDefault(const Constant(''))();
  TextColumn get changeNote => text().withDefault(const Constant(''))();
}
