import 'dart:convert';

import 'package:drift/drift.dart';

import '../../database/app_database.dart';
import '../../utils/id_generator.dart';

/// Canonical significant actions recorded in Activity History (Section 6).
///
/// Trivial UI navigation/hover events must never be logged here.
abstract final class ActivityAction {
  static const String create = 'create';
  static const String edit = 'edit';
  static const String delete = 'delete';
  static const String permanentDelete = 'permanent_delete';
  static const String completeTask = 'complete_task';
  static const String reopenTask = 'reopen_task';
  static const String updateGoal = 'update_goal';
  static const String archive = 'archive';
  static const String restore = 'restore';
  static const String changeCustomSection = 'change_custom_section';
  static const String backup = 'backup';
  static const String restoreBackup = 'restore_backup';
  static const String mergeTags = 'merge_tags';
}

/// Filter specification for querying Activity History.
class ActivityFilter {
  const ActivityFilter({
    this.module,
    this.action,
    this.fromUtcIso,
    this.toUtcIso,
    this.limit = 100,
  });

  final String? module;
  final String? action;
  final String? fromUtcIso;
  final String? toUtcIso;
  final int limit;
}

/// Records and queries significant user and system events locally offline.
class ActivityLogService {
  ActivityLogService(this._db);

  final AppDatabase _db;

  Future<String> record({
    required String module,
    required String action,
    required String entityType,
    required String entityId,
    required String summary,
    Map<String, Object?> metadata = const {},
    DateTime? now,
  }) async {
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc().toIso8601String();
    await _db.into(_db.activityLogs).insert(
          ActivityLogsCompanion.insert(
            id: id,
            module: module,
            action: action,
            entityType: entityType,
            entityId: entityId,
            summary: summary,
            metadataJson: Value(jsonEncode(metadata)),
            occurredAt: ts,
          ),
        );
    return id;
  }

  Stream<List<ActivityLog>> watchLogs([ActivityFilter filter = const ActivityFilter()]) {
    return _buildQuery(filter).watch();
  }

  Future<List<ActivityLog>> queryLogs([ActivityFilter filter = const ActivityFilter()]) {
    return _buildQuery(filter).get();
  }

  SimpleSelectStatement<$ActivityLogsTable, ActivityLog> _buildQuery(
    ActivityFilter filter,
  ) {
    final query = _db.select(_db.activityLogs);
    query.where((t) {
      Expression<bool> expr = const Constant(true);
      if (filter.module != null && filter.module!.isNotEmpty) {
        expr = expr & t.module.equals(filter.module!);
      }
      if (filter.action != null && filter.action!.isNotEmpty) {
        expr = expr & t.action.equals(filter.action!);
      }
      if (filter.fromUtcIso != null) {
        expr = expr & t.occurredAt.isBiggerOrEqualValue(filter.fromUtcIso!);
      }
      if (filter.toUtcIso != null) {
        expr = expr & t.occurredAt.isSmallerOrEqualValue(filter.toUtcIso!);
      }
      return expr;
    });
    query
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
      ..limit(filter.limit);
    return query;
  }
}
