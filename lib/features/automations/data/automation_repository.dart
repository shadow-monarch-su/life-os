import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/notifications/notification_center_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../../notes/data/note_repository.dart';
import '../../tasks/data/task_repository.dart';

/// Immutable event dispatched into the offline Automation Engine.
class AutomationEvent {
  const AutomationEvent({
    required this.triggerType,
    required this.entityId,
    required this.payload,
  });

  final String triggerType;
  final String entityId;
  final Map<String, dynamic> payload;
}

/// Execution context enforcing deterministic infinite-loop prevention
/// (`maxDepth` + visited rule+entity pair guard — Section 6 GLB-08).
class AutomationExecutionContext {
  AutomationExecutionContext({
    this.depth = 0,
    Set<String>? visitedKeys,
  }) : visitedKeys = visitedKeys ?? <String>{};

  static const int maxDepth = 3;
  final int depth;
  final Set<String> visitedKeys;

  bool canExecute(String ruleId, String entityId) {
    if (depth >= maxDepth) return false;
    return !visitedKeys.contains('$ruleId::$entityId');
  }

  AutomationExecutionContext enter(String ruleId, String entityId) {
    return AutomationExecutionContext(
      depth: depth + 1,
      visitedKeys: {...visitedKeys, '$ruleId::$entityId'},
    );
  }
}

/// Offline No-Code Automation Builder repository & deterministic rule engine
/// (`Trigger -> Conditions -> Actions`) with loop prevention, circuit breaker,
/// and run history logging (Section 6 — GLB-08).
class AutomationRepository {
  AutomationRepository(
    this._db,
    this._notifications,
    this._taskRepo,
    this._noteRepo,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final NotificationCenterService _notifications;
  final TaskRepository _taskRepo;
  final NoteRepository _noteRepo;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  static const int maxConsecutiveFailuresBeforeTrip = 5;

  Future<AutomationRule> createRule({
    required String name,
    required String triggerType,
    String description = '',
    Map<String, dynamic> triggerConfig = const {},
    List<Map<String, dynamic>> conditions = const [],
    List<Map<String, dynamic>> actions = const [],
    bool isEnabled = true,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Automation name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.automationRules).insert(
            AutomationRulesCompanion.insert(
              id: id,
              name: trimmed,
              description: Value(description.trim()),
              isEnabled: Value(isEnabled),
              triggerType: triggerType,
              triggerConfigJson: Value(jsonEncode(triggerConfig)),
              conditionsJson: Value(jsonEncode(conditions)),
              actionsJson: Value(jsonEncode(actions)),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'automation_rules',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed, 'trigger_type': triggerType},
      );
      await _activityLog.record(
        module: 'automations',
        action: ActivityAction.create,
        entityType: 'automation_rule',
        entityId: id,
        summary: 'Created automation "$trimmed" ($triggerType)',
      );
    });

    return (_db.select(_db.automationRules)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> setRuleEnabled(String ruleId, bool enabled) async {
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.automationRules)..where((t) => t.id.equals(ruleId)))
        .write(
      AutomationRulesCompanion(
        isEnabled: Value(enabled),
        consecutiveFailures: enabled ? const Value(0) : const Value.absent(),
        updatedAt: Value(iso),
      ),
    );
  }

  Future<void> moveRuleToTrash(String ruleId) async {
    final iso = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.automationRules)..where((t) => t.id.equals(ruleId)))
        .write(
      AutomationRulesCompanion(deletedAt: Value(iso), updatedAt: Value(iso)),
    );
  }

  /// Evaluates all enabled rules matching [event.triggerType], honoring
  /// loop-prevention guards and recording every run in `automation_runs`.
  Future<int> dispatchEvent(
    AutomationEvent event, {
    AutomationExecutionContext? context,
  }) async {
    final execCtx = context ?? AutomationExecutionContext();
    final rules = await (_db.select(_db.automationRules)
          ..where(
            (t) =>
                t.triggerType.equals(event.triggerType) &
                t.isEnabled.equals(true) &
                t.deletedAt.isNull() &
                t.archivedAt.isNull(),
          ))
        .get();

    var executedCount = 0;
    for (final rule in rules) {
      if (!execCtx.canExecute(rule.id, event.entityId)) {
        await _recordRun(
          ruleId: rule.id,
          triggerEntityId: event.entityId,
          status: 'loop_prevented',
          details:
              'Blocked recursive execution at depth ${execCtx.depth} (max ${AutomationExecutionContext.maxDepth}).',
        );
        continue;
      }

      if (!_matchesConditions(rule.conditionsJson, event.payload)) {
        continue;
      }

      final nextCtx = execCtx.enter(rule.id, event.entityId);
      try {
        final actions = _decodeList(rule.actionsJson);
        for (final action in actions) {
          await _executeAction(action, event, nextCtx);
        }
        await (_db.update(_db.automationRules)
              ..where((t) => t.id.equals(rule.id)))
            .write(const AutomationRulesCompanion(consecutiveFailures: Value(0)));
        await _recordRun(
          ruleId: rule.id,
          triggerEntityId: event.entityId,
          status: 'success',
          details: 'Executed ${actions.length} action(s).',
        );
        executedCount += 1;
      } catch (e) {
        final failures = rule.consecutiveFailures + 1;
        final tripped = failures >= maxConsecutiveFailuresBeforeTrip;
        await (_db.update(_db.automationRules)
              ..where((t) => t.id.equals(rule.id)))
            .write(
          AutomationRulesCompanion(
            consecutiveFailures: Value(failures),
            isEnabled: tripped ? const Value(false) : const Value.absent(),
          ),
        );
        await _recordRun(
          ruleId: rule.id,
          triggerEntityId: event.entityId,
          status: tripped ? 'disabled_after_errors' : 'error',
          details: e.toString(),
        );
      }
    }
    return executedCount;
  }

  bool _matchesConditions(
    String conditionsJson,
    Map<String, dynamic> payload,
  ) {
    final conditions = _decodeList(conditionsJson);
    for (final cond in conditions) {
      final field = cond['field'] as String?;
      final op = cond['op'] as String? ?? 'equals';
      final expected = cond['value']?.toString() ?? '';
      if (field == null) continue;
      final actual = payload[field]?.toString() ?? '';
      switch (op) {
        case 'equals':
          if (actual.toLowerCase() != expected.toLowerCase()) return false;
        case 'contains':
          if (!actual.toLowerCase().contains(expected.toLowerCase())) {
            return false;
          }
        case 'not_equals':
          if (actual.toLowerCase() == expected.toLowerCase()) return false;
      }
    }
    return true;
  }

  Future<void> _executeAction(
    Map<String, dynamic> action,
    AutomationEvent event,
    AutomationExecutionContext nextCtx,
  ) async {
    final type = action['type'] as String? ?? '';
    final titleTemplate = (action['title'] as String?) ?? 'Automation Action';
    final renderedTitle = titleTemplate.replaceAll(
      '{{title}}',
      event.payload['title']?.toString() ?? event.entityId,
    );

    switch (type) {
      case 'create_notification':
        await _notifications.scheduleReminder(
          module: (action['module'] as String?) ?? 'automations',
          title: renderedTitle,
          body: (action['body'] as String?) ??
              'Triggered by ${event.triggerType}',
          scheduledForLocal: DateTime.now(),
          entityType: 'automation',
          entityId: event.entityId,
        );
      case 'create_task':
        final task = await _taskRepo.createManualTask(
          title: renderedTitle,
          priority: (action['priority'] as String?) ?? 'medium',
          category: (action['category'] as String?) ?? 'automation',
          dueDate: LocalDate.today(),
        );
        // Dispatch chained event with loop guard context
        await dispatchEvent(
          AutomationEvent(
            triggerType: 'task_created',
            entityId: task.id,
            payload: {'title': task.title, 'priority': task.priority},
          ),
          context: nextCtx,
        );
      case 'create_note':
        final note = await _noteRepo.createNote(
          title: renderedTitle,
          bodyMarkdown: (action['body'] as String?) ?? '',
          category: (action['category'] as String?) ?? 'automation',
        );
        await dispatchEvent(
          AutomationEvent(
            triggerType: 'note_created',
            entityId: note.id,
            payload: {'title': note.title},
          ),
          context: nextCtx,
        );
      case 'fail_for_test':
        throw StateError('Simulated automation action failure');
      default:
        throw ArgumentError('Unsupported automation action "$type"');
    }
  }

  Future<void> _recordRun({
    required String ruleId,
    required String? triggerEntityId,
    required String status,
    required String details,
  }) {
    return _db.into(_db.automationRuns).insert(
          AutomationRunsCompanion.insert(
            id: IdGenerator.nextId(),
            ruleId: ruleId,
            triggerEntityId: Value(triggerEntityId),
            status: status,
            details: Value(details),
            executedAt: DateTime.now().toUtc().toIso8601String(),
          ),
        );
  }

  Stream<List<AutomationRule>> watchRules() {
    return watchTables(_db, [_db.automationRules], () {
      return (_db.select(_db.automationRules)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();
    });
  }

  Stream<List<AutomationRun>> watchRecentRuns({int limit = 30}) {
    return watchTables(_db, [_db.automationRuns], () {
      return (_db.select(_db.automationRuns)
            ..orderBy([(t) => OrderingTerm.desc(t.executedAt)])
            ..limit(limit))
          .get();
    });
  }

  static List<Map<String, dynamic>> _decodeList(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map<String, dynamic>>()
            .toList(growable: false);
      }
    } catch (_) {}
    return const [];
  }
}
