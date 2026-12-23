import '../../database/app_database.dart';
import 'backup_crypto_engine.dart';

/// Optional App Lock service stored strictly as a salted Argon2id verifier hash
/// (completely separate from backup encryption keys — Section 8 SEC-03).
class AppLockService {
  AppLockService(this._db, this._crypto);

  final AppDatabase _db;
  final BackupCryptoEngine _crypto;

  static const String _keyEnabled = 'security.app_lock_enabled';
  static const String _keyVerifier = 'security.app_lock_verifier';
  static const String _keyTimeoutMin = 'security.app_lock_timeout_minutes';

  Future<bool> isLockEnabled() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_keyEnabled)))
        .getSingleOrNull();
    return row?.valueJson == 'true';
  }

  Future<int> getAutoLockTimeoutMinutes() async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_keyTimeoutMin)))
        .getSingleOrNull();
    return int.tryParse(row?.valueJson ?? '') ?? 10;
  }

  /// Sets or rotates the App Lock PIN/password without ever storing plaintext.
  Future<void> enableAppLock({
    required String pinOrPassword,
    int autoLockMinutes = 10,
  }) async {
    if (pinOrPassword.trim().length < 4) {
      throw ArgumentError('App Lock PIN/password must be at least 4 characters.');
    }
    final verifier = await _crypto.createPasswordVerifier(pinOrPassword.trim());
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await _upsertSetting(_keyEnabled, 'true', nowIso);
      await _upsertSetting(_keyVerifier, verifier, nowIso);
      await _upsertSetting(_keyTimeoutMin, '$autoLockMinutes', nowIso);
    });
  }

  Future<void> disableAppLock() async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _db.transaction(() async {
      await _upsertSetting(_keyEnabled, 'false', nowIso);
      await (_db.delete(_db.appSettings)
            ..where((t) => t.key.equals(_keyVerifier)))
          .go();
    });
  }

  Future<bool> verifyUnlock(String attempt) async {
    final row = await (_db.select(_db.appSettings)
          ..where((t) => t.key.equals(_keyVerifier)))
        .getSingleOrNull();
    if (row == null || row.valueJson.isEmpty) return true;
    return _crypto.verifyPassword(attempt.trim(), row.valueJson);
  }

  Future<void> _upsertSetting(String key, String val, String nowIso) {
    return _db.into(_db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: key,
            valueJson: val,
            updatedAt: nowIso,
          ),
        );
  }
}
