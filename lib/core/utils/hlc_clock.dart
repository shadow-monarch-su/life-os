/// Compact Hybrid Logical Clock (HLC) generator for deterministic cross-device
/// change-journal ordering without a central server.
///
/// Format: `<utcEpochMillis padded 13>-<counter padded 4>-<deviceShort>`
class HlcClock {
  HlcClock({required this.deviceId});

  final String deviceId;
  int _lastPhysicalMs = 0;
  int _counter = 0;

  String get _deviceShort =>
      deviceId.length >= 8 ? deviceId.substring(0, 8) : deviceId;

  String next([DateTime? now]) {
    final physicalMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
    if (physicalMs > _lastPhysicalMs) {
      _lastPhysicalMs = physicalMs;
      _counter = 0;
    } else {
      _counter += 1;
    }
    final msPart = _lastPhysicalMs.toString().padLeft(13, '0');
    final ctrPart = _counter.toString().padLeft(4, '0');
    return '$msPart-$ctrPart-$_deviceShort';
  }

  /// Advances the local clock when applying a remote peer timestamp so future
  /// local writes sort strictly after observed remote events.
  void observe(String remoteHlc, [DateTime? now]) {
    final parts = remoteHlc.split('-');
    if (parts.length < 2) return;
    final remoteMs = int.tryParse(parts[0]) ?? 0;
    final remoteCtr = int.tryParse(parts[1]) ?? 0;
    final physicalMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;

    if (physicalMs > _lastPhysicalMs && physicalMs > remoteMs) {
      _lastPhysicalMs = physicalMs;
      _counter = 0;
    } else if (remoteMs > _lastPhysicalMs) {
      _lastPhysicalMs = remoteMs;
      _counter = remoteCtr + 1;
    } else if (remoteMs == _lastPhysicalMs) {
      _counter = (remoteCtr > _counter ? remoteCtr : _counter) + 1;
    }
  }
}
