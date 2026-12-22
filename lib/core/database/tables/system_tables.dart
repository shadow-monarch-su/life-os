import 'package:drift/drift.dart';

import 'entity_mixins.dart';

/// Key-value persistent offline application settings (theme, quiet hours,
/// display name, backup cadence, performance mode).
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get valueJson => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Persistent device identifier used by the incremental sync change journal.
class DeviceIdentities extends Table {
  TextColumn get deviceId => text()();
  TextColumn get deviceName => text()();
  TextColumn get platform => text()();
  TextColumn get createdAt => text()();

  @override
  Set<Column<Object>> get primaryKey => {deviceId};
}

/// Customizable Command Center Dashboard widget layout persisted locally and
/// included in full backups.
class DashboardWidgets extends Table with SyncableEntityColumns {
  TextColumn get widgetType => text()();
  TextColumn get title => text()();
  IntColumn get gridOrder => integer().withDefault(const Constant(0))();
  IntColumn get colSpan => integer().withDefault(const Constant(1))();
  IntColumn get rowSpan => integer().withDefault(const Constant(1))();
  TextColumn get configJson => text().withDefault(const Constant('{}'))();
  BoolColumn get isVisible => boolean().withDefault(const Constant(true))();
}

/// Pinned built-in or custom sections shown in navigation and Dashboard.
class NavigationPins extends Table with SyncableEntityColumns {
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}
