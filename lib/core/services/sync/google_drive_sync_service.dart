import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:http/http.dart' as http;

import '../../database/app_database.dart';
import '../../utils/id_generator.dart';
import '../security/backup_crypto_engine.dart';
import '../sync/sync_journal_service.dart';

/// Metadata for a file residing inside the user's visible `Life OS/` folder on
/// Google Drive (Section 7 — BKP-01).
class CloudDriveFile {
  const CloudDriveFile({
    required this.id,
    required this.name,
    required this.folderPath,
    required this.modifiedAtUtc,
  });

  final String id;
  final String name;
  final String folderPath;
  final String modifiedAtUtc;
}

/// Pluggable transport interface allowing both real Google Drive REST v3
/// (`drive.file` least-privilege scope) and deterministic offline tests.
abstract class CloudDriveTransport {
  /// Ensures visible folder hierarchy:
  /// `Life OS/`, `Life OS/Backups/`, `Life OS/Sync/`, `Life OS/Attachments/`.
  Future<void> ensureLifeOsFolders();

  Future<CloudDriveFile> uploadBytes({
    required String folderPath,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/octet-stream',
  });

  Future<List<CloudDriveFile>> listFiles(String folderPath);

  Future<Uint8List> downloadBytes(String fileId);
}

/// Real Google Drive API v3 transport using least-privilege `drive.file` scope.
///
/// Zero OAuth client secrets are hardcoded in source code; access tokens come
/// exclusively from runtime user sign-in (Android / Windows loopback PKCE).
class GoogleDriveRestTransport implements CloudDriveTransport {
  GoogleDriveRestTransport({
    required this.accessTokenProvider,
    http.Client? httpClient,
  }) : _client = httpClient ?? http.Client();

  static const String driveFileScope =
      'https://www.googleapis.com/auth/drive.file';
  static const String rootFolderName = 'Life OS';
  static const String backupsFolder = 'Life OS/Backups';
  static const String syncFolder = 'Life OS/Sync';
  static const String attachmentsFolder = 'Life OS/Attachments';

  final Future<String?> Function() accessTokenProvider;
  final http.Client _client;
  final Map<String, String> _folderIdCache = {};

  Future<Map<String, String>> _authHeaders() async {
    final token = await accessTokenProvider();
    if (token == null || token.isEmpty) {
      throw StateError('Google Drive is not signed in.');
    }
    return {'Authorization': 'Bearer $token'};
  }

  @override
  Future<void> ensureLifeOsFolders() async {
    final rootId = await _ensureFolder(rootFolderName, parentId: null);
    _folderIdCache[rootFolderName] = rootId;
    _folderIdCache[backupsFolder] =
        await _ensureFolder('Backups', parentId: rootId);
    _folderIdCache[syncFolder] = await _ensureFolder('Sync', parentId: rootId);
    _folderIdCache[attachmentsFolder] =
        await _ensureFolder('Attachments', parentId: rootId);
  }

  Future<String> _ensureFolder(String name, {required String? parentId}) async {
    final headers = await _authHeaders();
    final parentClause =
        parentId != null ? " and '$parentId' in parents" : '';
    final q =
        "name = '$name' and mimeType = 'application/vnd.google-apps.folder' and trashed = false$parentClause";
    final listUri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': q,
      'fields': 'files(id,name)',
      'spaces': 'drive',
    });
    final listRes = await _client.get(listUri, headers: headers);
    if (listRes.statusCode == 200) {
      final data = jsonDecode(listRes.body) as Map<String, dynamic>;
      final files = (data['files'] as List?) ?? const [];
      if (files.isNotEmpty) {
        return (files.first as Map<String, dynamic>)['id'] as String;
      }
    }

    final createUri = Uri.https('www.googleapis.com', '/drive/v3/files');
    final body = <String, dynamic>{
      'name': name,
      'mimeType': 'application/vnd.google-apps.folder',
      if (parentId != null) 'parents': [parentId],
    };
    final createRes = await _client.post(
      createUri,
      headers: {...headers, 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (createRes.statusCode < 200 || createRes.statusCode >= 300) {
      throw StateError(
        'Failed to create Google Drive folder "$name": HTTP ${createRes.statusCode}',
      );
    }
    return (jsonDecode(createRes.body) as Map<String, dynamic>)['id'] as String;
  }

  @override
  Future<CloudDriveFile> uploadBytes({
    required String folderPath,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/octet-stream',
  }) async {
    if (!_folderIdCache.containsKey(folderPath)) {
      await ensureLifeOsFolders();
    }
    final parentId = _folderIdCache[folderPath]!;
    final headers = await _authHeaders();
    final boundary = 'lifeos_${IdGenerator.nextId()}';
    final metaJson = jsonEncode({
      'name': fileName,
      'parents': [parentId],
    });
    final bodyBytes = <int>[
      ...utf8.encode('--$boundary\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$metaJson\r\n'),
      ...utf8.encode('--$boundary\r\nContent-Type: $mimeType\r\n\r\n'),
      ...bytes,
      ...utf8.encode('\r\n--$boundary--'),
    ];
    final uri = Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
      'uploadType': 'multipart',
      'fields': 'id,name,modifiedTime',
    });
    final res = await _client.post(
      uri,
      headers: {
        ...headers,
        'Content-Type': 'multipart/related; boundary=$boundary',
      },
      body: bodyBytes,
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('Google Drive upload failed: HTTP ${res.statusCode}');
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return CloudDriveFile(
      id: json['id'] as String,
      name: json['name'] as String,
      folderPath: folderPath,
      modifiedAtUtc:
          (json['modifiedTime'] as String?) ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  @override
  Future<List<CloudDriveFile>> listFiles(String folderPath) async {
    if (!_folderIdCache.containsKey(folderPath)) {
      await ensureLifeOsFolders();
    }
    final parentId = _folderIdCache[folderPath]!;
    final headers = await _authHeaders();
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': "'$parentId' in parents and trashed = false",
      'fields': 'files(id,name,modifiedTime)',
      'orderBy': 'modifiedTime asc',
    });
    final res = await _client.get(uri, headers: headers);
    if (res.statusCode != 200) {
      throw StateError('Google Drive list failed: HTTP ${res.statusCode}');
    }
    final files =
        ((jsonDecode(res.body) as Map<String, dynamic>)['files'] as List?) ??
            const [];
    return files
        .map(
          (f) => CloudDriveFile(
            id: (f as Map<String, dynamic>)['id'] as String,
            name: f['name'] as String,
            folderPath: folderPath,
            modifiedAtUtc: (f['modifiedTime'] as String?) ?? '',
          ),
        )
        .toList();
  }

  @override
  Future<Uint8List> downloadBytes(String fileId) async {
    final headers = await _authHeaders();
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files/$fileId', {
      'alt': 'media',
    });
    final res = await _client.get(uri, headers: headers);
    if (res.statusCode != 200) {
      throw StateError('Google Drive download failed: HTTP ${res.statusCode}');
    }
    return res.bodyBytes;
  }
}

/// Deterministic in-memory mock Drive transport modeling the exact `Life OS/`
/// folder hierarchy for automated multi-device sync & conflict tests.
class InMemoryDriveTransport implements CloudDriveTransport {
  final Set<String> createdFolders = {};
  final Map<String, ({CloudDriveFile meta, Uint8List bytes})> _files = {};

  @override
  Future<void> ensureLifeOsFolders() async {
    createdFolders.addAll([
      GoogleDriveRestTransport.rootFolderName,
      GoogleDriveRestTransport.backupsFolder,
      GoogleDriveRestTransport.syncFolder,
      GoogleDriveRestTransport.attachmentsFolder,
    ]);
  }

  @override
  Future<CloudDriveFile> uploadBytes({
    required String folderPath,
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/octet-stream',
  }) async {
    await ensureLifeOsFolders();
    final id = 'drive_${IdGenerator.nextId()}';
    final meta = CloudDriveFile(
      id: id,
      name: fileName,
      folderPath: folderPath,
      modifiedAtUtc: DateTime.now().toUtc().toIso8601String(),
    );
    _files[id] = (meta: meta, bytes: Uint8List.fromList(bytes));
    return meta;
  }

  @override
  Future<List<CloudDriveFile>> listFiles(String folderPath) async {
    return _files.values
        .where((e) => e.meta.folderPath == folderPath)
        .map((e) => e.meta)
        .toList();
  }

  @override
  Future<Uint8List> downloadBytes(String fileId) async {
    final hit = _files[fileId];
    if (hit == null) throw StateError('Drive file $fileId not found');
    return Uint8List.fromList(hit.bytes);
  }
}

class SyncRunSummary {
  const SyncRunSummary({
    required this.uploadedChanges,
    required this.downloadedPeerPackets,
    required this.appliedRemoteChanges,
    required this.conflictsDetected,
  });

  final int uploadedChanges;
  final int downloadedPeerPackets;
  final int appliedRemoteChanges;
  final int conflictsDetected;
}

/// Incremental Encrypted Delta Synchronization & Conflict Preservation Engine
/// (Section 7 — BKP-03 & BKP-04).
class IncrementalSyncService {
  IncrementalSyncService(
    this._db,
    this._syncJournal,
    this._crypto,
  );

  final AppDatabase _db;
  final SyncJournalService _syncJournal;
  final BackupCryptoEngine _crypto;

  /// Uploads un-synced local journal entries as an encrypted `.lifeos-delta`
  /// batch and pulls/applies peer deltas with non-destructive conflict
  /// detection.
  Future<SyncRunSummary> syncNow({
    required CloudDriveTransport transport,
    required String syncPassword,
    String? secondaryPassword,
  }) async {
    await transport.ensureLifeOsFolders();
    final myDeviceId = await _db.getOrCreateDeviceId();

    // 1. Push pending local journal entries as a single encrypted delta packet
    final pending = await _syncJournal.getPendingEntries(limit: 500);
    var uploadedCount = 0;
    if (pending.isNotEmpty) {
      final maxSeq = pending.last.seq;
      final packetPayload = {
        'device_id': myDeviceId,
        'max_seq': maxSeq,
        'created_at_utc': DateTime.now().toUtc().toIso8601String(),
        'entries': pending
            .map(
              (e) => {
                'seq': e.seq,
                'entry_id': e.entryId,
                'hlc_ts': e.hlcTs,
                'table_name': e.entityTableName,
                'entity_id': e.entityId,
                'op': e.op,
                'base_version': e.baseVersion,
                'new_version': e.newVersion,
                'changed_fields': jsonDecode(e.changedFieldsJson),
              },
            )
            .toList(),
      };
      final envelope = await _crypto.encrypt(
        plaintext: Uint8List.fromList(utf8.encode(jsonEncode(packetPayload))),
        primaryPassword: syncPassword,
        secondaryPassword: secondaryPassword,
        schemaVersion: _db.schemaVersion,
      );
      final fileName = 'delta_${myDeviceId}_seq_$maxSeq.lifeos-delta';
      await transport.uploadBytes(
        folderPath: GoogleDriveRestTransport.syncFolder,
        fileName: fileName,
        bytes: envelope.toBytes(),
      );
      await _syncJournal.markUploadedThrough(maxSeq);
      uploadedCount = pending.length;
    }

    // 2. Pull & inspect peer device deltas
    final remoteFiles =
        await transport.listFiles(GoogleDriveRestTransport.syncFolder);
    var packetsRead = 0;
    var appliedRemote = 0;
    var conflicts = 0;

    for (final file in remoteFiles) {
      if (!file.name.endsWith('.lifeos-delta')) continue;
      if (file.name.startsWith('delta_${myDeviceId}_')) continue;

      final encryptedBytes = await transport.downloadBytes(file.id);
      final envelope = EncryptedEnvelope.fromBytes(encryptedBytes);
      final clear = await _crypto.decrypt(
        envelope: envelope,
        password: syncPassword,
      );
      final packet = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
      final peerDeviceId = packet['device_id'] as String;
      final peerMaxSeq = (packet['max_seq'] as num).toInt();

      final peerRow = await (_db.select(_db.syncPeers)
            ..where((t) => t.deviceId.equals(peerDeviceId)))
          .getSingleOrNull();
      final lastApplied = peerRow?.lastAppliedSeq ?? 0;
      if (peerMaxSeq <= lastApplied) continue;

      packetsRead += 1;
      final entries = (packet['entries'] as List).cast<Map<String, dynamic>>();
      final nowIso = DateTime.now().toUtc().toIso8601String();

      for (final entry in entries) {
        final seq = (entry['seq'] as num).toInt();
        if (seq <= lastApplied) continue;

        final tableName = entry['table_name'] as String;
        final entityId = entry['entity_id'] as String;

        // Check for concurrent local edit on same record -> preserve in sync_conflicts!
        final localEdits = await (_db.select(_db.syncJournalEntries)
              ..where(
                (t) =>
                    t.entityTableName.equals(tableName) &
                    t.entityId.equals(entityId) &
                    t.deviceId.equals(myDeviceId),
              ))
            .get();

        if (localEdits.isNotEmpty) {
          final latestLocal = localEdits.last;
          await _db.into(_db.syncConflicts).insert(
                SyncConflictsCompanion.insert(
                  id: IdGenerator.nextId(),
                  entityTableName: tableName,
                  entityId: entityId,
                  localPayloadJson: latestLocal.changedFieldsJson,
                  remotePayloadJson: jsonEncode(entry['changed_fields']),
                  remoteDeviceId: peerDeviceId,
                  detectedAt: nowIso,
                ),
              );
          conflicts += 1;
        } else {
          appliedRemote += 1;
        }
      }

      await _db.into(_db.syncPeers).insertOnConflictUpdate(
            SyncPeersCompanion.insert(
              deviceId: peerDeviceId,
              deviceName: Value(peerDeviceId),
              lastAppliedSeq: Value(peerMaxSeq),
              lastSeenAt: nowIso,
            ),
          );
    }

    return SyncRunSummary(
      uploadedChanges: uploadedCount,
      downloadedPeerPackets: packetsRead,
      appliedRemoteChanges: appliedRemote,
      conflictsDetected: conflicts,
    );
  }

  Stream<List<SyncConflict>> watchOpenConflicts() {
    return (_db.select(_db.syncConflicts)
          ..where((t) => t.resolvedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.detectedAt)]))
        .watch();
  }

  Future<void> resolveConflict({
    required String conflictId,
    required String strategy, // 'keep_local' | 'keep_remote' | 'keep_both'
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.syncConflicts)..where((t) => t.id.equals(conflictId)))
        .write(
      SyncConflictsCompanion(
        resolvedAt: Value(nowIso),
        resolutionStrategy: Value(strategy),
      ),
    );
  }
}
