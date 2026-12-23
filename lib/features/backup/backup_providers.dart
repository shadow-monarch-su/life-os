import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/providers/core_providers.dart';
import '../../core/services/backup/backup_export_service.dart';
import '../../core/services/security/app_lock_service.dart';
import '../../core/services/security/backup_crypto_engine.dart';
import '../../core/services/sync/google_drive_sync_service.dart';
import '../creator/creator_providers.dart';

final backupCryptoEngineProvider = Provider<BackupCryptoEngine>((ref) {
  return BackupCryptoEngine();
});

final backupExportServiceProvider = Provider<BackupExportService>((ref) {
  return BackupExportService(
    ref.watch(appDatabaseProvider),
    ref.watch(backupCryptoEngineProvider),
    ref.watch(attachmentServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final incrementalSyncServiceProvider = Provider<IncrementalSyncService>((ref) {
  return IncrementalSyncService(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(backupCryptoEngineProvider),
  );
});

final appLockServiceProvider = Provider<AppLockService>((ref) {
  return AppLockService(
    ref.watch(appDatabaseProvider),
    ref.watch(backupCryptoEngineProvider),
  );
});

/// Runtime App Lock engaged state (true when locked screen overlay is active).
class AppLockStateNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void lock() => state = true;
  void unlock() => state = false;
}

final appLockEngagedProvider = NotifierProvider<AppLockStateNotifier, bool>(
  AppLockStateNotifier.new,
);

final backupHistoryStreamProvider = StreamProvider<List<BackupHistory>>((ref) {
  return ref.watch(backupExportServiceProvider).watchBackupHistory();
});

final openSyncConflictsProvider = StreamProvider<List<SyncConflict>>((ref) {
  return ref.watch(incrementalSyncServiceProvider).watchOpenConflicts();
});
