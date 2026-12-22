import 'package:drift/drift.dart';

import 'entity_mixins.dart';
import 'productivity_tables.dart';

// -----------------------------------------------------------------------------
// Personal Watchlist
// -----------------------------------------------------------------------------

/// Built-in and user-defined custom Watchlist categories.
class WatchlistCategories extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  BoolColumn get isEpisodic => boolean().withDefault(const Constant(false))();
  BoolColumn get isBuiltIn => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Watchlist entries with episode tracking, custom properties, and archive flow.
class WatchlistItems extends Table with SyncableEntityColumns {
  TextColumn get categoryId => text()
      .references(WatchlistCategories, #id, onDelete: KeyAction.restrict)();
  TextColumn get title => text()();
  TextColumn get url => text().withDefault(const Constant(''))();
  IntColumn get totalEpisodes => integer().nullable()();
  IntColumn get watchedEpisodes => integer().withDefault(const Constant(0))();
  TextColumn get status =>
      text().withDefault(const Constant('plan_to_watch'))();
  RealColumn get rating => real().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get customPropertiesJson =>
      text().withDefault(const Constant('{}'))();
  TextColumn get completedAt => text().nullable()();
}

/// Optional per-season breakdown for anime and multi-season series.
class WatchlistSeasons extends Table with SyncableEntityColumns {
  TextColumn get watchlistItemId =>
      text().references(WatchlistItems, #id, onDelete: KeyAction.cascade)();
  IntColumn get seasonNumber => integer()();
  TextColumn get title => text().withDefault(const Constant(''))();
  IntColumn get totalEpisodes => integer().withDefault(const Constant(0))();
  IntColumn get watchedEpisodes => integer().withDefault(const Constant(0))();
}

// -----------------------------------------------------------------------------
// Deep Voice Practice
// -----------------------------------------------------------------------------

/// Long-term vocal training goals (optionally linked to a general Goal).
class VoiceGoals extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get startDate => text()();
  TextColumn get targetDate => text().nullable()();
  TextColumn get linkedGoalId =>
      text().nullable().references(Goals, #id, onDelete: KeyAction.setNull)();
}

/// Daily recurring deep-voice exercises (effective from creation date onward).
class VoiceExercises extends Table with SyncableEntityColumns {
  TextColumn get voiceGoalId => text()
      .nullable()
      .references(VoiceGoals, #id, onDelete: KeyAction.setNull)();
  TextColumn get title => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get durationMinutes => integer().withDefault(const Constant(10))();
  TextColumn get recurrenceJson =>
      text().withDefault(const Constant('{"type":"daily"}'))();
  TextColumn get effectiveFromDate => text()();
  TextColumn get linkedTaskTemplateId => text()
      .nullable()
      .references(TaskTemplates, #id, onDelete: KeyAction.setNull)();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

/// Daily practice completion records retained permanently in history.
class VoiceSessionItems extends Table with SyncableEntityColumns {
  TextColumn get exerciseId =>
      text().references(VoiceExercises, #id, onDelete: KeyAction.cascade)();
  TextColumn get localDate => text()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  TextColumn get completedAt => text().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get recordingAttachmentId => text().nullable()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
        {exerciseId, localDate},
      ];
}

/// Separate measurable vocal improvement metrics (pitch Hz, resonance, clarity)
/// kept distinct from daily practice completion counts.
class VoiceMeasurements extends Table with SyncableEntityColumns {
  TextColumn get voiceGoalId => text()
      .nullable()
      .references(VoiceGoals, #id, onDelete: KeyAction.setNull)();
  TextColumn get recordedDate => text()();
  TextColumn get metricName => text()();
  RealColumn get metricValue => real()();
  TextColumn get unit => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get recordingAttachmentId => text().nullable()();
}
