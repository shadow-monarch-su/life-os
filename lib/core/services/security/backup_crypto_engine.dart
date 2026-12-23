import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hash_lib;
import 'package:cryptography/cryptography.dart';

/// Argon2id cost parameters embedded in each key slot so future upgrades stay
/// backward compatible while tests can run deterministically fast.
class KdfParams {
  const KdfParams({
    this.memoryKiB = 32768,
    this.iterations = 3,
    this.parallelism = 1,
  });

  /// Fast but genuine Argon2id settings strictly for automated unit tests.
  static const KdfParams fastTest = KdfParams(
    memoryKiB: 512,
    iterations: 1,
    parallelism: 1,
  );

  final int memoryKiB;
  final int iterations;
  final int parallelism;

  Map<String, dynamic> toJson() => {
        'memory_kib': memoryKiB,
        'iterations': iterations,
        'parallelism': parallelism,
      };

  factory KdfParams.fromJson(Map<String, dynamic> json) => KdfParams(
        memoryKiB: (json['memory_kib'] as num?)?.toInt() ?? 32768,
        iterations: (json['iterations'] as num?)?.toInt() ?? 3,
        parallelism: (json['parallelism'] as num?)?.toInt() ?? 1,
      );
}

/// Independent password slot wrapping the shared 256-bit random DEK via
/// Argon2id + AES-256-GCM (Section 8 — SEC-02).
class KeySlot {
  const KeySlot({
    required this.slotId,
    required this.saltB64,
    required this.nonceB64,
    required this.wrappedDekB64,
    required this.macB64,
    required this.kdfParams,
  });

  final String slotId; // 'slot_a' | 'slot_b'
  final String saltB64;
  final String nonceB64;
  final String wrappedDekB64;
  final String macB64;
  final KdfParams kdfParams;

  Map<String, dynamic> toJson() => {
        'slot_id': slotId,
        'kdf': 'argon2id',
        'kdf_params': kdfParams.toJson(),
        'salt_b64': saltB64,
        'nonce_b64': nonceB64,
        'wrapped_dek_b64': wrappedDekB64,
        'mac_b64': macB64,
      };

  factory KeySlot.fromJson(Map<String, dynamic> json) => KeySlot(
        slotId: json['slot_id'] as String,
        saltB64: json['salt_b64'] as String,
        nonceB64: json['nonce_b64'] as String,
        wrappedDekB64: json['wrapped_dek_b64'] as String,
        macB64: json['mac_b64'] as String,
        kdfParams: KdfParams.fromJson(
          (json['kdf_params'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}

/// Versioned authenticated encrypted container format (`lifeos.enc.v1`).
class EncryptedEnvelope {
  const EncryptedEnvelope({
    required this.formatVersion,
    required this.schemaVersion,
    required this.createdAtUtc,
    required this.payloadSha256,
    required this.nonceB64,
    required this.ciphertextB64,
    required this.macB64,
    required this.keySlots,
  });

  static const int currentFormatVersion = 1;

  final int formatVersion;
  final int schemaVersion;
  final String createdAtUtc;
  final String payloadSha256;
  final String nonceB64;
  final String ciphertextB64;
  final String macB64;
  final List<KeySlot> keySlots;

  List<int> get aadBytes => utf8.encode(
        'lifeos.enc.v$formatVersion|schema:$schemaVersion|sha256:$payloadSha256',
      );

  Map<String, dynamic> toJson() => {
        'magic': 'LIFE_OS_ENC',
        'format_version': formatVersion,
        'schema_version': schemaVersion,
        'cipher': 'AES-256-GCM',
        'created_at_utc': createdAtUtc,
        'payload_sha256': payloadSha256,
        'nonce_b64': nonceB64,
        'ciphertext_b64': ciphertextB64,
        'mac_b64': macB64,
        'key_slots': keySlots.map((s) => s.toJson()).toList(),
      };

  Uint8List toBytes() => Uint8List.fromList(utf8.encode(jsonEncode(toJson())));

  factory EncryptedEnvelope.fromBytes(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic> || decoded['magic'] != 'LIFE_OS_ENC') {
      throw const FormatException('Not a valid Life OS encrypted archive.');
    }
    final slotsRaw = decoded['key_slots'];
    if (slotsRaw is! List || slotsRaw.isEmpty) {
      throw const FormatException('Encrypted archive contains no key slots.');
    }
    return EncryptedEnvelope(
      formatVersion: (decoded['format_version'] as num).toInt(),
      schemaVersion: (decoded['schema_version'] as num).toInt(),
      createdAtUtc: decoded['created_at_utc'] as String,
      payloadSha256: decoded['payload_sha256'] as String,
      nonceB64: decoded['nonce_b64'] as String,
      ciphertextB64: decoded['ciphertext_b64'] as String,
      macB64: decoded['mac_b64'] as String,
      keySlots: slotsRaw
          .map((e) => KeySlot.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DecryptionException implements Exception {
  const DecryptionException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Authenticated client-side backup & sync crypto engine using **AES-256-GCM**
/// + **Argon2id** with **Two Independent Password Key Slots** wrapping a single
/// CSPRNG 256-bit DEK (Section 8 — SEC-01 & SEC-02).
///
/// Plaintext passwords are never stored. Either Password A or Password B alone
/// unlocks the backup; rotating one slot leaves the other intact.
class BackupCryptoEngine {
  BackupCryptoEngine({this.kdfParams = const KdfParams()});

  final KdfParams kdfParams;
  final AesGcm _aesGcm = AesGcm.with256bits();

  /// Encrypts [plaintext] under a fresh CSPRNG 256-bit DEK wrapped by
  /// [primaryPassword] (Slot A) and optionally [secondaryPassword] (Slot B).
  Future<EncryptedEnvelope> encrypt({
    required Uint8List plaintext,
    required String primaryPassword,
    String? secondaryPassword,
    int schemaVersion = 1,
    DateTime? now,
  }) async {
    if (primaryPassword.isEmpty) {
      throw ArgumentError('Primary backup password cannot be empty.');
    }

    // 1. Generate CSPRNG 256-bit random DEK
    final dek = await _aesGcm.newSecretKey();
    final dekBytes = await dek.extractBytes();

    // 2. Compute plaintext SHA-256 & encrypt payload with AES-256-GCM + AAD
    final digest = hash_lib.sha256.convert(plaintext).toString();
    final createdIso = (now ?? DateTime.now()).toUtc().toIso8601String();
    final aad = utf8.encode(
      'lifeos.enc.v${EncryptedEnvelope.currentFormatVersion}|schema:$schemaVersion|sha256:$digest',
    );
    final payloadNonce = _aesGcm.newNonce();
    final secretBox = await _aesGcm.encrypt(
      plaintext,
      secretKey: dek,
      nonce: payloadNonce,
      aad: aad,
    );

    // 3. Wrap identical DEK in Slot A (and optionally independent Slot B)
    final slots = <KeySlot>[
      await _wrapDekForSlot(
        slotId: 'slot_a',
        dekBytes: dekBytes,
        password: primaryPassword,
      ),
    ];
    if (secondaryPassword != null && secondaryPassword.isNotEmpty) {
      slots.add(
        await _wrapDekForSlot(
          slotId: 'slot_b',
          dekBytes: dekBytes,
          password: secondaryPassword,
        ),
      );
    }

    return EncryptedEnvelope(
      formatVersion: EncryptedEnvelope.currentFormatVersion,
      schemaVersion: schemaVersion,
      createdAtUtc: createdIso,
      payloadSha256: digest,
      nonceB64: base64Encode(secretBox.nonce),
      ciphertextB64: base64Encode(secretBox.cipherText),
      macB64: base64Encode(secretBox.mac.bytes),
      keySlots: slots,
    );
  }

  /// Attempts to unwrap the DEK from any key slot using [password], decrypts
  /// payload with AES-256-GCM, and verifies both GCM MAC and SHA-256 integrity.
  Future<Uint8List> decrypt({
    required EncryptedEnvelope envelope,
    required String password,
  }) async {
    if (password.isEmpty) {
      throw const DecryptionException('Password cannot be empty.');
    }
    final dek = await _unwrapDekWithAnySlot(envelope.keySlots, password);
    if (dek == null) {
      throw const DecryptionException(
        'Incorrect backup password — unable to unwrap encryption key.',
      );
    }

    try {
      final box = SecretBox(
        base64Decode(envelope.ciphertextB64),
        nonce: base64Decode(envelope.nonceB64),
        mac: Mac(base64Decode(envelope.macB64)),
      );
      final clear = await _aesGcm.decrypt(
        box,
        secretKey: dek,
        aad: envelope.aadBytes,
      );
      final actualSha = hash_lib.sha256.convert(clear).toString();
      if (actualSha != envelope.payloadSha256) {
        throw const DecryptionException(
          'Backup integrity checksum mismatch — archive may be corrupted.',
        );
      }
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const DecryptionException(
        'Backup authentication failed — archive header or ciphertext was tampered with.',
      );
    }
  }

  /// Rotates a single password slot (`slot_a` or `slot_b`) without changing or
  /// invalidating the other slot, re-wrapping the exact same DEK (SEC-02).
  Future<EncryptedEnvelope> rotatePasswordSlot({
    required EncryptedEnvelope envelope,
    required String currentUnlockPassword,
    required String targetSlotId,
    required String newSlotPassword,
  }) async {
    if (newSlotPassword.isEmpty) {
      throw ArgumentError('New password for $targetSlotId cannot be empty.');
    }
    final dek =
        await _unwrapDekWithAnySlot(envelope.keySlots, currentUnlockPassword);
    if (dek == null) {
      throw const DecryptionException(
        'Current unlock password is incorrect.',
      );
    }
    final dekBytes = await dek.extractBytes();
    final updatedSlot = await _wrapDekForSlot(
      slotId: targetSlotId,
      dekBytes: dekBytes,
      password: newSlotPassword,
    );

    final nextSlots = [
      for (final slot in envelope.keySlots)
        if (slot.slotId != targetSlotId) slot,
      updatedSlot,
    ];

    return EncryptedEnvelope(
      formatVersion: envelope.formatVersion,
      schemaVersion: envelope.schemaVersion,
      createdAtUtc: envelope.createdAtUtc,
      payloadSha256: envelope.payloadSha256,
      nonceB64: envelope.nonceB64,
      ciphertextB64: envelope.ciphertextB64,
      macB64: envelope.macB64,
      keySlots: nextSlots,
    );
  }

  /// Derives a salted Argon2id password verifier hash for App Lock (never
  /// storing plaintext PINs or passwords — SEC-03).
  Future<String> createPasswordVerifier(String secret) async {
    final salt = SecretKeyData.random(length: 16).bytes;
    final derived = await _deriveKek(
      password: secret,
      salt: salt,
      params: kdfParams,
    );
    final hashBytes = await derived.extractBytes();
    return jsonEncode({
      'alg': 'argon2id',
      'params': kdfParams.toJson(),
      'salt_b64': base64Encode(salt),
      'hash_b64': base64Encode(hashBytes),
    });
  }

  Future<bool> verifyPassword(String secret, String encodedVerifier) async {
    try {
      final map = jsonDecode(encodedVerifier) as Map<String, dynamic>;
      final params = KdfParams.fromJson(map['params'] as Map<String, dynamic>);
      final salt = base64Decode(map['salt_b64'] as String);
      final expected = base64Decode(map['hash_b64'] as String);
      final derived = await _deriveKek(
        password: secret,
        salt: salt,
        params: params,
      );
      final actual = await derived.extractBytes();
      return _constantTimeEquals(actual, expected);
    } catch (_) {
      return false;
    }
  }

  Future<KeySlot> _wrapDekForSlot({
    required String slotId,
    required List<int> dekBytes,
    required String password,
  }) async {
    final salt = SecretKeyData.random(length: 16).bytes;
    final kek = await _deriveKek(
      password: password,
      salt: salt,
      params: kdfParams,
    );
    final nonce = _aesGcm.newNonce();
    final wrapped = await _aesGcm.encrypt(
      dekBytes,
      secretKey: kek,
      nonce: nonce,
      aad: utf8.encode('lifeos.slot:$slotId'),
    );
    return KeySlot(
      slotId: slotId,
      saltB64: base64Encode(salt),
      nonceB64: base64Encode(wrapped.nonce),
      wrappedDekB64: base64Encode(wrapped.cipherText),
      macB64: base64Encode(wrapped.mac.bytes),
      kdfParams: kdfParams,
    );
  }

  Future<SecretKey?> _unwrapDekWithAnySlot(
    List<KeySlot> slots,
    String password,
  ) async {
    for (final slot in slots) {
      try {
        final kek = await _deriveKek(
          password: password,
          salt: base64Decode(slot.saltB64),
          params: slot.kdfParams,
        );
        final box = SecretBox(
          base64Decode(slot.wrappedDekB64),
          nonce: base64Decode(slot.nonceB64),
          mac: Mac(base64Decode(slot.macB64)),
        );
        final dekBytes = await _aesGcm.decrypt(
          box,
          secretKey: kek,
          aad: utf8.encode('lifeos.slot:${slot.slotId}'),
        );
        if (dekBytes.length == 32) {
          return SecretKey(dekBytes);
        }
      } on SecretBoxAuthenticationError {
        // Try next independent slot
      }
    }
    return null;
  }

  Future<SecretKey> _deriveKek({
    required String password,
    required List<int> salt,
    required KdfParams params,
  }) {
    final argon2 = Argon2id(
      memory: params.memoryKiB,
      parallelism: params.parallelism,
      iterations: params.iterations,
      hashLength: 32,
    );
    return argon2.deriveKeyFromPassword(password: password, nonce: salt);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
