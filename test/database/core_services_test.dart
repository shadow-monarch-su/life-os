import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/services/activity/activity_log_service.dart';
import 'package:life_os/core/services/notifications/notification_center_service.dart';
import 'package:life_os/core/services/relationships/entity_link_service.dart';
import 'package:life_os/core/services/search/global_search_service.dart';
import 'package:life_os/core/services/settings/settings_service.dart';
import 'package:life_os/core/services/sync/sync_journal_service.dart';
import 'package:life_os/core/services/tags/tags_service.dart';
import 'package:life_os/core/services/trash/trash_service.dart';
import 'package:life_os/core/utils/hlc_clock.dart';
import 'package:life_os/core/utils/id_generator.dart';
import 'package:life_os/core/utils/local_date.dart';

void main() {
  late AppDatabase db;
  late SyncJournalService syncJournal;
  late ActivityLogService activityLog;
  late GlobalSearchService search;
  late SettingsService settings;
  late TagsService tags;
  late EntityLinkService links;
  late TrashService trash;
  late NotificationCenterService notifications;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    syncJournal = SyncJournalService(db);
    activityLog = ActivityLogService(db);
    search = GlobalSearchService(db);
    settings = SettingsService(db, syncJournal);
    tags = TagsService(db, syncJournal, activityLog);
    links = EntityLinkService(db, syncJournal);
    trash = TrashService(db, search, syncJournal, activityLog);
    notifications = NotificationCenterService(db, settings, syncJournal);
  });

  tearDown(() async {
    await db.close();
  });

  group('GlobalSearchService (SQLite FTS5)', () {
    test('Searches title, body, custom fields, and tags offline with archive & module filters',
        () async {
      await search.upsertDocument(
        entityType: 'note',
        entityId: 'n1',
        module: 'notes',
        category: 'script',
        itemDate: '2026-12-20',
        title: 'YouTube Retention Hook Framework',
        body: 'Open with an immediate curiosity gap.',
        tagsText: 'scripting retention',
      );
      await search.upsertDocument(
        entityType: 'custom_record',
        entityId: 'c1',
        module: 'custom_sections',
        category: 'sponsors',
        isArchived: true,
        itemDate: '2026-11-10',
        title: 'Studio Microphone Deal',
        customText: 'retention bonus clause',
        tagsText: 'sponsorship',
      );

      // Default excludes archived records
      final activeHits = await search.search(
        const GlobalSearchQuery(text: 'retention'),
      );
      expect(activeHits.length, 1);
      expect(activeHits.single.entityId, 'n1');

      // Including archived finds both built-in note and custom field text
      final allHits = await search.search(
        const GlobalSearchQuery(text: 'retention', includeArchived: true),
      );
      expect(allHits.length, 2);

      // Module + date range filtering works offline
      final filtered = await search.search(
        const GlobalSearchQuery(
          text: 'retention',
          module: 'custom_sections',
          includeArchived: true,
          fromDate: '2026-11-01',
          toDate: '2026-11-30',
        ),
      );
      expect(filtered.length, 1);
      expect(filtered.single.entityId, 'c1');

      // Special punctuation never crashes FTS5 syntax
      final safePunctuation = await search.search(
        const GlobalSearchQuery(text: 'hook - "gap" *** (test)'),
      );
      expect(safePunctuation.length, 0);
    });
  });

  group('TagsService (Global, Scoped, Rename & Atomic Merge)', () {
    test('Merges duplicate tags across entities cleanly without PK collisions',
        () async {
      final tagA = await tags.createTag(name: 'YT Script');
      final tagB = await tags.createTag(name: 'YouTube Scripts');

      // Entity 1 has BOTH tags; Entity 2 has only tagA
      await tags.attachTag(tagId: tagA.id, entityType: 'note', entityId: 'e1');
      await tags.attachTag(tagId: tagB.id, entityType: 'note', entityId: 'e1');
      await tags.attachTag(tagId: tagA.id, entityType: 'note', entityId: 'e2');

      final reassigned = await tags.mergeTags(
        sourceTagId: tagA.id,
        targetTagId: tagB.id,
      );
      expect(reassigned, 2);

      final e1Tags = await tags.getTagsForEntity(
        entityType: 'note',
        entityId: 'e1',
      );
      final e2Tags = await tags.getTagsForEntity(
        entityType: 'note',
        entityId: 'e2',
      );
      expect(e1Tags.map((t) => t.id), [tagB.id]);
      expect(e2Tags.map((t) => t.id), [tagB.id]);

      // Source tag moved to Trash (soft deleted), not silently vanished
      final trashed = await trash.listTrashedItems();
      expect(trashed.any((e) => e.entityId == tagA.id), isTrue);

      await tags.renameTag(tagId: tagB.id, newName: 'Scripts');
      final renamed =
          await (db.select(db.tags)..where((t) => t.id.equals(tagB.id)))
              .getSingle();
      expect(renamed.name, 'Scripts');
    });
  });

  group('EntityLinkService (1:1, 1:N, M:N Cardinality)', () {
    test('Enforces 1:1 and 1:N cardinality rules while supporting M:N links',
        () async {
      // 1:1 link succeeds once, blocks conflicting second link
      await links.createLink(
        sourceType: 'content_title',
        sourceId: 't1',
        targetType: 'content_script',
        targetId: 's1',
        relationLabel: 'primary_script',
        cardinality: RelationCardinality.oneToOne,
      );
      await expectLater(
        () => links.createLink(
          sourceType: 'content_title',
          sourceId: 't1',
          targetType: 'content_script',
          targetId: 's2',
          relationLabel: 'primary_script',
          cardinality: RelationCardinality.oneToOne,
        ),
        throwsA(isA<RelationCardinalityException>()),
      );

      // 1:N allows one goal -> many tasks, blocks one task -> two goals on same label
      await links.createLink(
        sourceType: 'goal',
        sourceId: 'g1',
        targetType: 'task_instance',
        targetId: 'tk1',
        relationLabel: 'goal_task',
        cardinality: RelationCardinality.oneToMany,
      );
      await links.createLink(
        sourceType: 'goal',
        sourceId: 'g1',
        targetType: 'task_instance',
        targetId: 'tk2',
        relationLabel: 'goal_task',
        cardinality: RelationCardinality.oneToMany,
      );
      await expectLater(
        () => links.createLink(
          sourceType: 'goal',
          sourceId: 'g2',
          targetType: 'task_instance',
          targetId: 'tk1',
          relationLabel: 'goal_task',
          cardinality: RelationCardinality.oneToMany,
        ),
        throwsA(isA<RelationCardinalityException>()),
      );

      // Bidirectional query from child sees parent
      final childLinks = await links.getLinksFor(
        entityType: 'task_instance',
        entityId: 'tk1',
      );
      expect(childLinks.length, 1);
      expect(childLinks.single.sourceId, 'g1');
    });
  });

  group('TrashService (6-Month Retention vs Separate Archive)', () {
    test('Auto-purges Trash older than 180 days while preserving recent Trash and Archive',
        () async {
      final now = DateTime.utc(2026, 12, 22, 12, 0);
      final expiredIso =
          now.subtract(const Duration(days: 185)).toIso8601String();
      final recentIso =
          now.subtract(const Duration(days: 15)).toIso8601String();
      final createdIso =
          now.subtract(const Duration(days: 200)).toIso8601String();

      // 1. Expired trashed note (> 180 days)
      await db.into(db.notes).insert(
            NotesCompanion.insert(
              id: 'note_expired',
              title: 'Old Deleted Note',
              noteDate: '2026-06-01',
              createdAt: createdIso,
              updatedAt: expiredIso,
              deletedAt: Value(expiredIso),
            ),
          );
      await search.upsertDocument(
        entityType: 'note',
        entityId: 'note_expired',
        module: 'notes',
        title: 'Old Deleted Note',
      );

      // 2. Recent trashed note (15 days ago — must be kept)
      await db.into(db.notes).insert(
            NotesCompanion.insert(
              id: 'note_recent_trash',
              title: 'Recently Deleted Note',
              noteDate: '2026-12-01',
              createdAt: createdIso,
              updatedAt: recentIso,
              deletedAt: Value(recentIso),
            ),
          );

      // 3. Archived note (200 days old — Archive is NOT Trash, must NEVER purge)
      await db.into(db.notes).insert(
            NotesCompanion.insert(
              id: 'note_archived',
              title: 'Long-Term Archived Note',
              noteDate: '2026-05-01',
              createdAt: createdIso,
              updatedAt: createdIso,
              archivedAt: Value(createdIso),
            ),
          );

      final purged = await trash.purgeExpiredTrash(now: now);
      expect(purged, 1);

      final remainingNotes = await db.select(db.notes).get();
      final ids = remainingNotes.map((n) => n.id).toSet();
      expect(ids, containsAll(['note_recent_trash', 'note_archived']));
      expect(ids, isNot(contains('note_expired')));

      // Restore recent trash item cleanly
      await trash.restoreItem(tableName: 'notes', entityId: 'note_recent_trash');
      final restored = await (db.select(db.notes)
            ..where((t) => t.id.equals('note_recent_trash')))
          .getSingle();
      expect(restored.deletedAt, isNull);
    });
  });

  group('NotificationCenterService (Offline Quiet Hours & Snooze)', () {
    test('Defers overnight quiet-hours reminders cleanly and respects module prefs',
        () async {
      await settings.setQuietHours(
        enabled: true,
        start: '22:00',
        end: '07:00',
      );
      await settings.setModuleNotificationEnabled('habits', false);

      // Disabled module returns null without creating notification
      final suppressed = await notifications.scheduleReminder(
        module: 'habits',
        title: 'Suppressed habit reminder',
        scheduledForLocal: DateTime(2026, 12, 22, 10, 0),
      );
      expect(suppressed, isNull);

      // 23:15 local time falls inside 22:00-07:00 -> deferred to 07:00 next day
      final deferred = await notifications.scheduleReminder(
        module: 'tasks',
        title: 'Late-night task reminder',
        scheduledForLocal: DateTime(2026, 12, 22, 23, 15),
      );
      expect(deferred, isNotNull);
      final scheduledLocal = DateTime.parse(deferred!.scheduledFor).toLocal();
      expect(scheduledLocal.year, 2026);
      expect(scheduledLocal.month, 12);
      expect(scheduledLocal.day, 23);
      expect(scheduledLocal.hour, 7);
      expect(scheduledLocal.minute, 0);

      // Snooze & read status updates work offline
      await notifications.markRead(deferred.id);
      final unreadAfterRead = await notifications.watchUnreadCount().first;
      expect(unreadAfterRead, 0);

      await notifications.snooze(
        notificationId: deferred.id,
        duration: const Duration(hours: 2),
        now: DateTime(2026, 12, 23, 9, 0),
      );
      final unreadAfterSnooze = await notifications.watchUnreadCount().first;
      expect(unreadAfterSnooze, 1);
    });
  });

  group('SyncJournal, ActivityLog, LocalDate & HlcClock', () {
    test('HLC clock preserves strict monotonic order and LocalDate handles calendar math',
        () {
      final clock = HlcClock(deviceId: IdGenerator.nextDeviceId());
      final fixed = DateTime.utc(2026, 12, 22, 12, 0);
      final h1 = clock.next(fixed);
      final h2 = clock.next(fixed);
      expect(h2.compareTo(h1), greaterThan(0));

      final day = LocalDate.parse('2026-12-31');
      expect(day.addDays(1).toIsoString(), '2027-01-01');
    });

    test('SyncJournal tracks pending mutations, upload watermarks, and conflicts',
        () async {
      final seq1 = await syncJournal.recordMutation(
        tableName: 'notes',
        entityId: 'n1',
        op: SyncOp.upsert,
        changedFields: {'title': 'Draft'},
      );
      final seq2 = await syncJournal.recordMutation(
        tableName: 'notes',
        entityId: 'n1',
        op: SyncOp.upsert,
        baseVersion: 1,
        newVersion: 2,
        changedFields: {'title': 'Final'},
      );
      expect(seq2, greaterThan(seq1));
      expect((await syncJournal.getPendingEntries()).length, 2);

      await syncJournal.markUploadedThrough(seq1);
      expect((await syncJournal.getPendingEntries()).length, 1);

      final conflictId = await syncJournal.recordConflict(
        tableName: 'notes',
        entityId: 'n1',
        localPayload: {'title': 'Local Edit'},
        remotePayload: {'title': 'Windows Edit'},
        remoteDeviceId: 'win-device-1',
      );
      expect((await syncJournal.watchOpenConflicts().first).length, 1);

      await syncJournal.markConflictResolved(
        conflictId: conflictId,
        strategy: 'keep_both',
      );
      expect(await syncJournal.watchOpenConflicts().first, isEmpty);
    });

    test('ActivityLog filters by module and action accurately', () async {
      await activityLog.record(
        module: 'tasks',
        action: ActivityAction.completeTask,
        entityType: 'task_instance',
        entityId: 't1',
        summary: 'Completed daily script writing',
      );
      await activityLog.record(
        module: 'settings',
        action: ActivityAction.backup,
        entityType: 'backup',
        entityId: 'b1',
        summary: 'Created local safety backup',
      );

      final taskLogs = await activityLog.queryLogs(
        const ActivityFilter(module: 'tasks', action: ActivityAction.completeTask),
      );
      expect(taskLogs.length, 1);
      expect(taskLogs.single.entityId, 't1');
    });
  });
}
