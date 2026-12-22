import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../services/activity/activity_log_service.dart';
import '../services/notifications/notification_center_service.dart';
import '../services/relationships/entity_link_service.dart';
import '../services/search/global_search_service.dart';
import '../services/settings/settings_service.dart';
import '../services/sync/sync_journal_service.dart';
import '../services/tags/tags_service.dart';
import '../services/trash/trash_service.dart';

/// Root singleton SQLite/Drift database provider. Override in tests with
/// `AppDatabase(executor: NativeDatabase.memory())`.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});

final syncJournalServiceProvider = Provider<SyncJournalService>((ref) {
  return SyncJournalService(ref.watch(appDatabaseProvider));
});

final activityLogServiceProvider = Provider<ActivityLogService>((ref) {
  return ActivityLogService(ref.watch(appDatabaseProvider));
});

final globalSearchServiceProvider = Provider<GlobalSearchService>((ref) {
  return GlobalSearchService(ref.watch(appDatabaseProvider));
});

final settingsServiceProvider = Provider<SettingsService>((ref) {
  return SettingsService(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
  );
});

final tagsServiceProvider = Provider<TagsService>((ref) {
  return TagsService(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final entityLinkServiceProvider = Provider<EntityLinkService>((ref) {
  return EntityLinkService(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
  );
});

final trashServiceProvider = Provider<TrashService>((ref) {
  return TrashService(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final notificationCenterServiceProvider =
    Provider<NotificationCenterService>((ref) {
  return NotificationCenterService(
    ref.watch(appDatabaseProvider),
    ref.watch(settingsServiceProvider),
    ref.watch(syncJournalServiceProvider),
  );
});

/// Live stream of persistent SQLite settings driving ThemeMode, Reduce
/// Transparency, Quiet Hours, and Display Name across restarts.
final settingsStreamProvider = StreamProvider<LifeOsSettings>((ref) {
  return ref.watch(settingsServiceProvider).watchSettings();
});

/// Live count of unread offline notifications.
final unreadNotificationCountProvider = StreamProvider<int>((ref) {
  return ref.watch(notificationCenterServiceProvider).watchUnreadCount();
});

/// Live count of unuploaded incremental sync journal mutations.
final pendingSyncCountProvider = StreamProvider<int>((ref) {
  return ref.watch(syncJournalServiceProvider).watchPendingUploadCount();
});

/// Live database health & integrity diagnostics.
final databaseHealthProvider = FutureProvider<DatabaseHealthSnapshot>((ref) {
  return ref.watch(appDatabaseProvider).inspectHealth();
});

/// Runs non-destructive offline startup maintenance (6-month Trash auto-purge)
/// once per session without blocking UI launch.
final startupMaintenanceProvider = FutureProvider<int>((ref) async {
  final settings = await ref.read(settingsServiceProvider).loadSettings();
  return ref.read(trashServiceProvider).purgeExpiredTrash(
        retentionDays: settings.trashRetentionDays,
      );
});
