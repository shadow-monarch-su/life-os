import 'package:drift/drift.dart';

import 'entity_mixins.dart';

// -----------------------------------------------------------------------------
// Custom No-Code Section Builder (Day-One Core Architecture Requirement)
// -----------------------------------------------------------------------------

/// User-created database sections built without programming.
class CustomSections extends Table with SyncableEntityColumns {
  TextColumn get name => text()();
  TextColumn get slug => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get iconName => text().withDefault(const Constant('layers'))();
  TextColumn get defaultViewId => text().nullable()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Typed field definitions belonging to a [CustomSections] schema.
///
/// Supported `fieldType` values: `text`, `long_text`, `number`, `date`,
/// `checkbox`, `select`, `multi_select`, `url`, `files`, `images`,
/// `relationship`.
class CustomFields extends Table with SyncableEntityColumns {
  TextColumn get sectionId =>
      text().references(CustomSections, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get fieldType => text()();
  TextColumn get configJson => text().withDefault(const Constant('{}'))();
  BoolColumn get isRequired => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Records inside a custom section. `valuesJson` maps immutable
/// `custom_fields.id` UUIDs to typed values so renaming fields never breaks
/// offline sync or historical records.
class CustomRecords extends Table with SyncableEntityColumns {
  TextColumn get sectionId =>
      text().references(CustomSections, #id, onDelete: KeyAction.cascade)();
  TextColumn get primaryTitle => text()();
  TextColumn get valuesJson => text().withDefault(const Constant('{}'))();
}

/// Configurable views for a custom section: `list`, `gallery`, `table`,
/// `calendar`, and `board`.
class CustomViews extends Table with SyncableEntityColumns {
  TextColumn get sectionId =>
      text().references(CustomSections, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text()();
  TextColumn get viewType => text().withDefault(const Constant('list'))();
  TextColumn get filtersJson => text().withDefault(const Constant('[]'))();
  TextColumn get sortsJson => text().withDefault(const Constant('[]'))();
  TextColumn get groupByFieldId => text().nullable()();
  TextColumn get visibleFieldIdsJson =>
      text().withDefault(const Constant('[]'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}
