import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';

/// Persists customizable Command Center Dashboard widget layout (add, remove,
/// toggle visibility, reorder, resize, restore default) and navigation pins.
class DashboardRepository {
  DashboardRepository(this._db, this._syncJournal);

  final AppDatabase _db;
  final SyncJournalService _syncJournal;

  Stream<List<DashboardWidget>> watchWidgets({bool visibleOnly = false}) {
    final q = _db.select(_db.dashboardWidgets)
      ..where((t) {
        var expr = t.deletedAt.isNull();
        if (visibleOnly) {
          expr = expr & t.isVisible.equals(true);
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.asc(t.gridOrder)]);
    return q.watch();
  }

  Future<void> setWidgetVisibility(String widgetId, bool isVisible) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await (_db.update(_db.dashboardWidgets)
            ..where((t) => t.id.equals(widgetId)))
          .write(
        DashboardWidgetsCompanion(
          isVisible: Value(isVisible),
          updatedAt: Value(nowIso),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'dashboard_widgets',
        entityId: widgetId,
        op: SyncOp.upsert,
        changedFields: {'is_visible': isVisible},
      );
    });
  }

  /// Toggles widget width between compact (`1`) and wide (`2`).
  Future<void> setWidgetColSpan(String widgetId, int colSpan) async {
    final clamped = colSpan.clamp(1, 2);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.dashboardWidgets)
          ..where((t) => t.id.equals(widgetId)))
        .write(
      DashboardWidgetsCompanion(
        colSpan: Value(clamped),
        updatedAt: Value(nowIso),
      ),
    );
  }

  /// Moves a widget up (`delta = -1`) or down (`delta = 1`) cleanly.
  Future<void> reorderWidget(String widgetId, int delta) async {
    final all = await (_db.select(_db.dashboardWidgets)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.gridOrder)]))
        .get();
    final idx = all.indexWhere((w) => w.id == widgetId);
    if (idx == -1) return;
    final targetIdx = (idx + delta).clamp(0, all.length - 1);
    if (targetIdx == idx) return;

    final reordered = List<DashboardWidget>.from(all);
    final moved = reordered.removeAt(idx);
    reordered.insert(targetIdx, moved);

    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      for (var i = 0; i < reordered.length; i++) {
        await (_db.update(_db.dashboardWidgets)
              ..where((t) => t.id.equals(reordered[i].id)))
            .write(
          DashboardWidgetsCompanion(
            gridOrder: Value(i),
            updatedAt: Value(nowIso),
          ),
        );
      }
    });
  }

  /// Restores the factory default Dashboard Command Center widget layout.
  Future<void> restoreDefaultLayout() async {
    await _db.transaction(() async {
      await _db.delete(_db.dashboardWidgets).go();
      await _db.seedDefaultDashboardLayout();
    });
  }

  // ---------------------------------------------------------------------------
  // Navigation Pins (Favourite Modules & Custom Sections)
  // ---------------------------------------------------------------------------

  Stream<List<NavigationPin>> watchPins() {
    return (_db.select(_db.navigationPins)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .watch();
  }

  Future<void> togglePin({
    required String targetType,
    required String targetId,
  }) async {
    final existing = await (_db.select(_db.navigationPins)
          ..where(
            (t) =>
                t.targetType.equals(targetType) &
                t.targetId.equals(targetId) &
                t.deletedAt.isNull(),
          ))
        .getSingleOrNull();

    final nowIso = DateTime.now().toUtc().toIso8601String();
    if (existing != null) {
      await (_db.update(_db.navigationPins)
            ..where((t) => t.id.equals(existing.id)))
          .write(
        NavigationPinsCompanion(
          deletedAt: Value(nowIso),
          updatedAt: Value(nowIso),
        ),
      );
      return;
    }

    final current = await (_db.select(_db.navigationPins)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final deviceId = await _db.getOrCreateDeviceId();
    await _db.into(_db.navigationPins).insert(
          NavigationPinsCompanion.insert(
            id: IdGenerator.nextId(),
            targetType: targetType,
            targetId: targetId,
            sortOrder: Value(current.length),
            createdAt: nowIso,
            updatedAt: nowIso,
            lastModifiedBy: Value(deviceId),
          ),
        );
  }
}
