import 'package:drift/drift.dart';

import 'entity_mixins.dart';

// -----------------------------------------------------------------------------
// Shared Global System Services (Day-One Core Architecture)
// -----------------------------------------------------------------------------

/// Global (`scopeModule == null`) and module-scoped tags supporting rename,
/// atomic merge, and delete.
class Tags extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get normalizedName => text()();
  TextColumn get scopeModule => text().nullable()();
  TextColumn get colorToken => text().withDefault(const Constant('accent'))();
}

/// Polymorphic tag attachment join table supporting multiple tags per built-in
/// or custom record.
class EntityTags extends Table {
  TextColumn get tagId =>
      text().references(Tags, #id, onDelete: KeyAction.cascade)();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {tagId, entityType, entityId};
}

/// Universal cross-module relationships (`one_to_one`, `one_to_many`,
/// `many_to_many`) preserved across backup, restore, and incremental sync.
class EntityLinks extends Table with SyncableEntityColumns {
  TextColumn get sourceType => text()();
  TextColumn get sourceId => text()();
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  TextColumn get relationLabel =>
      text().withDefault(const Constant('related_to'))();
  TextColumn get cardinality =>
      text().withDefault(const Constant('many_to_many'))();
}

/// Content-addressed local file, image, document, and audio attachments stored
/// on disk outside SQLite BLOBs and deduplicated by SHA-256.
class Attachments extends Table with SyncableEntityColumns {
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get fileName => text()();
  TextColumn get mimeType => text()();
  IntColumn get byteSize => integer()();
  TextColumn get sha256 => text()();
  TextColumn get localRelPath => text()();
  TextColumn get driveFileId => text().nullable()();
  BoolColumn get isEncryptedRemote =>
      boolean().withDefault(const Constant(false))();
}

/// Significant action audit trail filterable by date, module, and action.
class ActivityLogs extends Table {
  TextColumn get id => text()();
  TextColumn get module => text()();
  TextColumn get action => text()();
  TextColumn get entityType => text()();
  TextColumn get entityId => text()();
  TextColumn get summary => text()();
  TextColumn get metadataJson => text().withDefault(const Constant('{}'))();
  TextColumn get occurredAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 100% offline Notification Center records supporting snooze, read/unread,
/// quiet-hours deferral, and per-module preferences.
class AppNotifications extends Table with SyncableEntityColumns {
  TextColumn get module => text()();
  TextColumn get entityType => text().nullable()();
  TextColumn get entityId => text().nullable()();
  TextColumn get title => text()();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get scheduledFor => text()();
  TextColumn get snoozedUntil => text().nullable()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  TextColumn get status => text().withDefault(const Constant('scheduled'))();
  IntColumn get osNotificationId => integer().nullable()();
}

/// Universal Template Library storing reusable starting snapshots (copied on
/// instantiation, never live-linked).
class Templates extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get targetModule => text()();
  TextColumn get customSectionId => text().nullable()();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  TextColumn get category => text().withDefault(const Constant('general'))();
}

/// Offline No-Code Automation rules (`Trigger -> Conditions -> Actions`) with
/// circuit-breaker failure tracking.
class AutomationRules extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  BoolColumn get isEnabled => boolean().withDefault(const Constant(true))();
  TextColumn get triggerType => text()();
  TextColumn get triggerConfigJson => text().withDefault(const Constant('{}'))();
  TextColumn get conditionsJson => text().withDefault(const Constant('[]'))();
  TextColumn get actionsJson => text().withDefault(const Constant('[]'))();
  IntColumn get consecutiveFailures =>
      integer().withDefault(const Constant(0))();
}

/// Execution and loop-prevention log for [AutomationRules].
class AutomationRuns extends Table {
  TextColumn get id => text()();
  TextColumn get ruleId =>
      text().references(AutomationRules, #id, onDelete: KeyAction.cascade)();
  TextColumn get triggerEntityId => text().nullable()();
  TextColumn get status => text()();
  TextColumn get details => text().withDefault(const Constant(''))();
  TextColumn get executedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
