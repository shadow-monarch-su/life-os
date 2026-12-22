import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../utils/id_generator.dart';
import '../settings/settings_service.dart';
import '../sync/sync_journal_service.dart';

/// Quiet-hours configuration supporting both daytime and overnight spans
/// (e.g. `22:00` to `07:00`).
class QuietHoursWindow {
  const QuietHoursWindow({
    required this.enabled,
    required this.startMinutes,
    required this.endMinutes,
  });

  factory QuietHoursWindow.fromSettings(LifeOsSettings settings) {
    return QuietHoursWindow(
      enabled: settings.quietHoursEnabled,
      startMinutes: _parseHhMm(settings.quietHoursStart, fallbackMinutes: 22 * 60),
      endMinutes: _parseHhMm(settings.quietHoursEnd, fallbackMinutes: 7 * 60),
    );
  }

  final bool enabled;
  final int startMinutes;
  final int endMinutes;

  bool contains(DateTime localTime) {
    if (!enabled) return false;
    final mins = localTime.hour * 60 + localTime.minute;
    if (startMinutes == endMinutes) return false;
    if (startMinutes < endMinutes) {
      return mins >= startMinutes && mins < endMinutes;
    }
    // Overnight window (e.g. 22:00 -> 07:00)
    return mins >= startMinutes || mins < endMinutes;
  }

  /// If [desiredLocalTime] falls inside Quiet Hours, defers delivery cleanly to
  /// the end of the quiet window; otherwise returns [desiredLocalTime].
  DateTime deferIfQuiet(DateTime desiredLocalTime) {
    if (!contains(desiredLocalTime)) return desiredLocalTime;
    final endHour = endMinutes ~/ 60;
    final endMinute = endMinutes % 60;
    final currentMins = desiredLocalTime.hour * 60 + desiredLocalTime.minute;

    var targetDate = DateTime(
      desiredLocalTime.year,
      desiredLocalTime.month,
      desiredLocalTime.day,
      endHour,
      endMinute,
    );
    if (startMinutes > endMinutes && currentMins >= startMinutes) {
      targetDate = targetDate.add(const Duration(days: 1));
    }
    return targetDate;
  }

  static int _parseHhMm(String raw, {required int fallbackMinutes}) {
    final parts = raw.split(':');
    if (parts.length != 2) return fallbackMinutes;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return fallbackMinutes;
    }
    return h * 60 + m;
  }
}

/// Offline Notification Center service managing reminders, read/unread state,
/// snoozing, quiet-hours deferral, and per-module preferences (Section 6).
class NotificationCenterService {
  NotificationCenterService(this._db, this._settings, this._syncJournal);

  final AppDatabase _db;
  final SettingsService _settings;
  final SyncJournalService _syncJournal;

  /// Schedules a new offline notification respecting module preferences and
  /// quiet-hours deferral. Returns `null` if notifications are disabled for
  /// [module].
  Future<AppNotification?> scheduleReminder({
    required String module,
    required String title,
    String body = '',
    required DateTime scheduledForLocal,
    String? entityType,
    String? entityId,
  }) async {
    final prefs = await _settings.loadSettings();
    final enabledForModule = prefs.moduleNotificationEnabled[module] ?? true;
    if (!enabledForModule) return null;

    final quietWindow = QuietHoursWindow.fromSettings(prefs);
    final effectiveLocal = quietWindow.deferIfQuiet(scheduledForLocal);
    final scheduledUtcIso = effectiveLocal.toUtc().toIso8601String();
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final id = IdGenerator.nextId();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.appNotifications).insert(
            AppNotificationsCompanion.insert(
              id: id,
              module: module,
              entityType: Value(entityType),
              entityId: Value(entityId),
              title: title.trim(),
              body: Value(body.trim()),
              scheduledFor: scheduledUtcIso,
              isRead: const Value(false),
              status: const Value('scheduled'),
              createdAt: nowIso,
              updatedAt: nowIso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'app_notifications',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'module': module,
          'title': title.trim(),
          'scheduled_for': scheduledUtcIso,
        },
      );
    });

    return (_db.select(_db.appNotifications)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Stream<List<AppNotification>> watchNotifications({bool unreadOnly = false}) {
    final query = _db.select(_db.appNotifications)
      ..where((t) {
        var expr = t.deletedAt.isNull() & t.status.isNotValue('dismissed');
        if (unreadOnly) {
          expr = expr & t.isRead.equals(false);
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.scheduledFor)]);
    return query.watch();
  }

  Stream<int> watchUnreadCount() {
    return watchNotifications(unreadOnly: true).map((rows) => rows.length);
  }

  Future<void> markRead(String notificationId, {bool isRead = true}) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.appNotifications)
          ..where((t) => t.id.equals(notificationId)))
        .write(
      AppNotificationsCompanion(
        isRead: Value(isRead),
        updatedAt: Value(nowIso),
      ),
    );
  }

  Future<void> markAllRead() async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.appNotifications)
          ..where((t) => t.isRead.equals(false) & t.deletedAt.isNull()))
        .write(
      AppNotificationsCompanion(
        isRead: const Value(true),
        updatedAt: Value(nowIso),
      ),
    );
  }

  Future<void> snooze({
    required String notificationId,
    required Duration duration,
    DateTime? now,
  }) async {
    final base = now ?? DateTime.now();
    final snoozedLocal = base.add(duration);
    final prefs = await _settings.loadSettings();
    final effectiveLocal =
        QuietHoursWindow.fromSettings(prefs).deferIfQuiet(snoozedLocal);
    final snoozedUtcIso = effectiveLocal.toUtc().toIso8601String();
    final nowIso = base.toUtc().toIso8601String();

    await (_db.update(_db.appNotifications)
          ..where((t) => t.id.equals(notificationId)))
        .write(
      AppNotificationsCompanion(
        snoozedUntil: Value(snoozedUtcIso),
        scheduledFor: Value(snoozedUtcIso),
        isRead: const Value(false),
        status: const Value('scheduled'),
        updatedAt: Value(nowIso),
      ),
    );
  }

  Future<void> dismiss(String notificationId) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.appNotifications)
          ..where((t) => t.id.equals(notificationId)))
        .write(
      AppNotificationsCompanion(
        status: const Value('dismissed'),
        isRead: const Value(true),
        updatedAt: Value(nowIso),
      ),
    );
  }
}
