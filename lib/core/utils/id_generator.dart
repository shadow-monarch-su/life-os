import 'package:uuid/uuid.dart';

/// Generates globally unique, time-sortable UUIDv7 identifiers for all offline
/// Life OS records across Android, Windows, and future devices.
abstract final class IdGenerator {
  static const Uuid _uuid = Uuid();

  static String nextId() => _uuid.v7();

  static String nextDeviceId() => _uuid.v4();
}
