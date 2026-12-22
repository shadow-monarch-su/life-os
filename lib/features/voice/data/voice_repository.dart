import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/table_watch_helper.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/search/global_search_service.dart';
import '../../../core/services/sync/sync_journal_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/local_date.dart';
import '../domain/voice_stats_calculator.dart';

/// Daily exercise session item joined with its exercise template.
class VoiceDailyDrill {
  const VoiceDailyDrill({
    required this.exercise,
    required this.sessionItem,
  });

  final VoiceExercise exercise;
  final VoiceSessionItem sessionItem;
}

/// Offline-first repository for Deep Voice Practice (Section 5I):
/// - Long-term vocal goals
/// - Daily recurring exercises with `effectiveFromDate` (adding new drills
///   updates today onward without distorting past days' history)
/// - Fresh daily reset retaining every past completed & incomplete record
/// - Separate measurable vocal improvement logs (`voice_measurements`)
class VoiceRepository {
  VoiceRepository(
    this._db,
    this._search,
    this._syncJournal,
    this._activityLog,
  );

  final AppDatabase _db;
  final GlobalSearchService _search;
  final SyncJournalService _syncJournal;
  final ActivityLogService _activityLog;

  // ---------------------------------------------------------------------------
  // Voice Goals
  // ---------------------------------------------------------------------------

  Future<VoiceGoal> createVoiceGoal({
    required String name,
    String description = '',
    LocalDate? startDate,
    LocalDate? targetDate,
    String? linkedGoalId,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Voice goal name cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final startStr = (startDate ?? LocalDate.today()).toIsoString();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.voiceGoals).insert(
            VoiceGoalsCompanion.insert(
              id: id,
              name: trimmed,
              description: Value(description.trim()),
              startDate: startStr,
              targetDate: Value(targetDate?.toIsoString()),
              linkedGoalId: Value(linkedGoalId),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _search.upsertDocument(
        entityType: 'voice_goal',
        entityId: id,
        module: 'deep_voice',
        category: 'voice_goal',
        itemDate: startStr,
        title: trimmed,
        body: description.trim(),
      );
      await _syncJournal.recordMutation(
        tableName: 'voice_goals',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {'name': trimmed},
      );
    });

    return (_db.select(_db.voiceGoals)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Stream<List<VoiceGoal>> watchVoiceGoals() {
    return watchTables(_db, [_db.voiceGoals], () {
      return (_db.select(_db.voiceGoals)
            ..where((t) => t.deletedAt.isNull() & t.archivedAt.isNull())
            ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
          .get();
    });
  }

  // ---------------------------------------------------------------------------
  // Daily Recurring Exercises & Fresh Daily Session Generation
  // ---------------------------------------------------------------------------

  Future<VoiceExercise> createExercise({
    required String title,
    String description = '',
    int durationMinutes = 10,
    String? voiceGoalId,
    LocalDate? effectiveFromDate,
    DateTime? now,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Exercise title cannot be empty.');
    }
    final id = IdGenerator.nextId();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final effDate = effectiveFromDate ?? LocalDate.fromDateTime(ts.toLocal());
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.voiceExercises).insert(
            VoiceExercisesCompanion.insert(
              id: id,
              voiceGoalId: Value(voiceGoalId),
              title: trimmed,
              description: Value(description.trim()),
              durationMinutes: Value(durationMinutes),
              effectiveFromDate: effDate.toIsoString(),
              isActive: const Value(true),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'voice_exercises',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'title': trimmed,
          'effective_from_date': effDate.toIsoString(),
        },
        now: ts,
      );
      await _activityLog.record(
        module: 'deep_voice',
        action: ActivityAction.create,
        entityType: 'voice_exercise',
        entityId: id,
        summary: 'Added recurring voice drill "$trimmed"',
        now: ts,
      );
    });

    // Materialize today's session item immediately for effectiveFromDate onward
    await ensureSessionForDate(effDate, now: ts);

    return (_db.select(_db.voiceExercises)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Idempotently generates fresh session rows for [localDate] for every active
  /// exercise whose `effectiveFromDate <= localDate`, leaving all past days
  /// untouched in archive history.
  Future<int> ensureSessionForDate(LocalDate localDate, {DateTime? now}) async {
    final dateIso = localDate.toIsoString();
    final ts = (now ?? DateTime.now()).toUtc();
    final iso = ts.toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();

    final exercises = await (_db.select(_db.voiceExercises)
          ..where(
            (t) =>
                t.isActive.equals(true) &
                t.deletedAt.isNull() &
                t.archivedAt.isNull(),
          ))
        .get();

    var created = 0;
    await _db.transaction(() async {
      for (final ex in exercises) {
        if (localDate.compareTo(LocalDate.parse(ex.effectiveFromDate)) < 0) {
          continue;
        }
        final existing = await (_db.select(_db.voiceSessionItems)
              ..where(
                (t) =>
                    t.exerciseId.equals(ex.id) & t.localDate.equals(dateIso),
              ))
            .getSingleOrNull();
        if (existing != null) continue;

        final itemId = IdGenerator.nextId();
        await _db.into(_db.voiceSessionItems).insert(
              VoiceSessionItemsCompanion.insert(
                id: itemId,
                exerciseId: ex.id,
                localDate: dateIso,
                isCompleted: const Value(false),
                createdAt: iso,
                updatedAt: iso,
                lastModifiedBy: Value(deviceId),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        created += 1;
      }
    });
    return created;
  }

  Future<void> toggleDrillCompleted({
    required String sessionItemId,
    required bool isCompleted,
    String? notes,
    String? recordingAttachmentId,
  }) async {
    final existing = await (_db.select(_db.voiceSessionItems)
          ..where((t) => t.id.equals(sessionItemId)))
        .getSingle();
    final iso = DateTime.now().toUtc().toIso8601String();
    final deviceId = await _db.getOrCreateDeviceId();
    final nextVersion = existing.syncVersion + 1;

    await _db.transaction(() async {
      await (_db.update(_db.voiceSessionItems)
            ..where((t) => t.id.equals(sessionItemId)))
          .write(
        VoiceSessionItemsCompanion(
          isCompleted: Value(isCompleted),
          completedAt: Value(isCompleted ? iso : null),
          notes: notes != null ? Value(notes.trim()) : const Value.absent(),
          recordingAttachmentId: recordingAttachmentId != null
              ? Value(recordingAttachmentId)
              : const Value.absent(),
          updatedAt: Value(iso),
          syncVersion: Value(nextVersion),
          lastModifiedBy: Value(deviceId),
        ),
      );
      await _syncJournal.recordMutation(
        tableName: 'voice_session_items',
        entityId: sessionItemId,
        op: SyncOp.upsert,
        baseVersion: existing.syncVersion,
        newVersion: nextVersion,
        changedFields: {'is_completed': isCompleted},
      );
    });
  }

  Stream<List<VoiceDailyDrill>> watchDailyDrills(LocalDate date) {
    final dateIso = date.toIsoString();
    return watchTables(_db, [_db.voiceExercises, _db.voiceSessionItems],
        () async {
      final items = await (_db.select(_db.voiceSessionItems)
            ..where(
              (t) => t.localDate.equals(dateIso) & t.deletedAt.isNull(),
            ))
          .get();
      if (items.isEmpty) return const <VoiceDailyDrill>[];
      final exercises = await _db.select(_db.voiceExercises).get();
      final exMap = {for (final e in exercises) e.id: e};
      return [
        for (final item in items)
          if (exMap.containsKey(item.exerciseId) &&
              exMap[item.exerciseId]!.deletedAt == null)
            VoiceDailyDrill(exercise: exMap[item.exerciseId]!, sessionItem: item),
      ];
    });
  }

  /// Watches historical archive of all past days (completed & missed drills).
  Stream<List<VoiceDailyDrill>> watchArchiveHistory(LocalDate beforeDate) {
    final beforeIso = beforeDate.toIsoString();
    return watchTables(_db, [_db.voiceExercises, _db.voiceSessionItems],
        () async {
      final items = await (_db.select(_db.voiceSessionItems)
            ..where(
              (t) =>
                  t.localDate.isSmallerThanValue(beforeIso) &
                  t.deletedAt.isNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.localDate)]))
          .get();
      if (items.isEmpty) return const <VoiceDailyDrill>[];
      final exercises = await _db.select(_db.voiceExercises).get();
      final exMap = {for (final e in exercises) e.id: e};
      return [
        for (final item in items)
          if (exMap.containsKey(item.exerciseId))
            VoiceDailyDrill(exercise: exMap[item.exerciseId]!, sessionItem: item),
      ];
    });
  }

  Stream<VoicePracticeAnalytics> watchAnalytics(LocalDate today) {
    return watchTables(_db, [_db.voiceSessionItems], () async {
      final items = await (_db.select(_db.voiceSessionItems)
            ..where((t) => t.deletedAt.isNull()))
          .get();
      return VoiceStatsCalculator.compute(allItems: items, today: today);
    });
  }

  // ---------------------------------------------------------------------------
  // Separate Measurable Vocal Improvement Logs (Section 5I — DVP-04)
  // ---------------------------------------------------------------------------

  Future<VoiceMeasurement> recordVocalMeasurement({
    required String metricName,
    required double metricValue,
    String unit = '',
    String notes = '',
    String? voiceGoalId,
    String? recordingAttachmentId,
    LocalDate? recordedDate,
  }) async {
    final id = IdGenerator.nextId();
    final iso = DateTime.now().toUtc().toIso8601String();
    final dateIso = (recordedDate ?? LocalDate.today()).toIsoString();
    final deviceId = await _db.getOrCreateDeviceId();

    await _db.transaction(() async {
      await _db.into(_db.voiceMeasurements).insert(
            VoiceMeasurementsCompanion.insert(
              id: id,
              voiceGoalId: Value(voiceGoalId),
              recordedDate: dateIso,
              metricName: metricName.trim(),
              metricValue: metricValue,
              unit: Value(unit.trim()),
              notes: Value(notes.trim()),
              recordingAttachmentId: Value(recordingAttachmentId),
              createdAt: iso,
              updatedAt: iso,
              lastModifiedBy: Value(deviceId),
            ),
          );
      await _syncJournal.recordMutation(
        tableName: 'voice_measurements',
        entityId: id,
        op: SyncOp.upsert,
        changedFields: {
          'metric_name': metricName.trim(),
          'metric_value': metricValue,
          'unit': unit.trim(),
        },
      );
      await _activityLog.record(
        module: 'deep_voice',
        action: ActivityAction.create,
        entityType: 'voice_measurement',
        entityId: id,
        summary: 'Logged vocal metric $metricName: $metricValue $unit',
      );
    });

    return (_db.select(_db.voiceMeasurements)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Stream<List<VoiceMeasurement>> watchMeasurements() {
    return watchTables(_db, [_db.voiceMeasurements], () {
      return (_db.select(_db.voiceMeasurements)
            ..where((t) => t.deletedAt.isNull())
            ..orderBy([
              (t) => OrderingTerm.desc(t.recordedDate),
              (t) => OrderingTerm.desc(t.createdAt),
            ]))
          .get();
    });
  }
}
