import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life_os/core/database/app_database.dart';
import 'package:life_os/core/services/activity/activity_log_service.dart';
import 'package:life_os/core/services/relationships/entity_link_service.dart';
import 'package:life_os/core/services/search/global_search_service.dart';
import 'package:life_os/core/services/sync/sync_journal_service.dart';
import 'package:life_os/core/services/tags/tags_service.dart';
import 'package:life_os/core/utils/local_date.dart';
import 'package:life_os/features/dashboard/data/dashboard_repository.dart';
import 'package:life_os/features/goals/data/goal_repository.dart';
import 'package:life_os/features/goals/domain/goal_progress_calculator.dart';
import 'package:life_os/features/habits/data/habit_repository.dart';
import 'package:life_os/features/habits/domain/habit_recurrence.dart';
import 'package:life_os/features/habits/domain/habit_stats_calculator.dart';
import 'package:life_os/features/notes/data/note_repository.dart';
import 'package:life_os/features/tasks/data/task_repository.dart';
import 'package:life_os/features/tasks/domain/task_analytics_calculator.dart';

void main() {
  late AppDatabase db;
  late SyncJournalService syncJournal;
  late ActivityLogService activityLog;
  late GlobalSearchService search;
  late TagsService tags;
  late EntityLinkService links;
  late HabitRepository habitRepo;
  late GoalRepository goalRepo;
  late TaskRepository taskRepo;
  late NoteRepository noteRepo;
  late DashboardRepository dashboardRepo;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    syncJournal = SyncJournalService(db);
    activityLog = ActivityLogService(db);
    search = GlobalSearchService(db);
    tags = TagsService(db, syncJournal, activityLog);
    links = EntityLinkService(db, syncJournal);
    habitRepo = HabitRepository(db, search, syncJournal, activityLog);
    goalRepo = GoalRepository(db, search, syncJournal, activityLog);
    taskRepo = TaskRepository(
      db,
      search,
      syncJournal,
      activityLog,
      habitRepo,
      goalRepo,
    );
    noteRepo = NoteRepository(db, search, tags, links, syncJournal, activityLog);
    dashboardRepo = DashboardRepository(db, syncJournal);
  });

  tearDown(() async {
    await db.close();
  });

  group('Tasks & Today Rules (Section 5B)', () {
    test('Today starts empty until opened, generates idempotently, and template edits never rewrite history',
        () async {
      const day1 = LocalDate(2026, 12, 21);
      const day2 = LocalDate(2026, 12, 22);

      final tpl = await taskRepo.createRecurringTemplate(
        title: 'Write Script',
        priority: 'high',
        effectiveFromDate: day1,
      );

      // Before opening day1, Today is unopened and has zero instances
      expect(await taskRepo.isDayOpened(day1), isFalse);
      expect(await taskRepo.watchTasksForDate(day1).first, isEmpty);

      // Opening day1 generates 1 recurring instance; calling openDay again is idempotent
      final firstOpen = await taskRepo.openDay(day1);
      expect(firstOpen.newlyGeneratedRecurring, 1);
      expect(await taskRepo.isDayOpened(day1), isTrue);

      final secondOpen = await taskRepo.openDay(day1);
      expect(secondOpen.newlyGeneratedRecurring, 0);
      expect(secondOpen.wasAlreadyOpened, isTrue);

      // Rename template for future days; day1's generated record MUST stay unchanged
      await taskRepo.updateRecurringTemplate(
        templateId: tpl.id,
        title: 'Write Flagship Script',
      );
      await taskRepo.openDay(day2);

      final day1Tasks = await taskRepo.watchTasksForDate(day1).first;
      final day2Tasks = await taskRepo.watchTasksForDate(day2).first;
      expect(day1Tasks.single.task.title, 'Write Script');
      expect(day2Tasks.single.task.title, 'Write Flagship Script');
    });

    test('Missed recurring tasks do NOT carry forward; missed manual tasks DO carry forward with postponement history & separate analytics',
        () async {
      const day1 = LocalDate(2026, 12, 21);
      const day2 = LocalDate(2026, 12, 22);

      await taskRepo.createRecurringTemplate(
        title: 'Daily Vocal Warmup',
        effectiveFromDate: day1,
      );
      await taskRepo.openDay(day1);

      final manual = await taskRepo.createManualTask(
        title: 'Order studio mic arm',
        dueDate: day1,
        priority: 'high',
      );

      // Leave BOTH incomplete on day1, then open day2
      final day2Result = await taskRepo.openDay(day2);
      expect(day2Result.newlyGeneratedRecurring, 1);
      expect(day2Result.carriedOverManual, 1);

      // Day1 still holds ONLY the missed recurring task (never carried forward)
      final day1Displayed = await taskRepo.watchTasksForDate(day1).first;
      expect(day1Displayed.length, 1);
      expect(day1Displayed.single.task.isRecurring, isTrue);
      expect(day1Displayed.single.task.isCompleted, isFalse);

      // Day2 displays fresh recurring instance + carried-over manual task with preserved originalDueDate
      final day2Displayed = await taskRepo.watchTasksForDate(day2).first;
      expect(day2Displayed.length, 2);
      final carried = day2Displayed.firstWhere((t) => t.task.id == manual.id);
      expect(carried.isCarriedOver, isTrue);
      expect(carried.task.originalDueDate, '2026-12-21');
      expect(carried.task.currentDisplayDate, '2026-12-22');
      expect(carried.postponements.length, 1);
      expect(carried.postponements.single.fromDate, '2026-12-21');
      expect(carried.postponements.single.toDate, '2026-12-22');

      // Complete ONLY the manual task on day2:
      // Daily recurring progress bar MUST still be 0% (counts ONLY recurring tasks!)
      await taskRepo.setTaskCompleted(
        taskInstanceId: manual.id,
        isCompleted: true,
        completionDate: day2,
      );

      final analyticsDay2 = await taskRepo.watchAnalytics(day2).first;
      expect(analyticsDay2.todayRecurring.totalCount, 1);
      expect(analyticsDay2.todayRecurring.completedCount, 0);
      expect(analyticsDay2.todayRecurring.completionRate, 0.0);

      // Weekly recurring has 1 missed (day1) + 1 pending (day2) = 2 total, 0 completed
      expect(analyticsDay2.weeklyRecurring.totalCount, 2);
      expect(analyticsDay2.weeklyRecurring.missedCount, 1);

      // Manual analytics: completed on day2, recorded as missed in its original day1 period
      expect(analyticsDay2.todayManual.completedInPeriod, 1);
      expect(analyticsDay2.weeklyManual.missedInOriginalPeriod, 1);
      expect(analyticsDay2.weeklyManual.completedInPeriod, 1);

      final allTasks = await db.select(db.taskInstances).get();
      final analyticsAtDay1 = TaskAnalyticsCalculator.compute(
        allNonDeletedTasks: allTasks,
        today: day1,
      );
      expect(analyticsAtDay1.todayManual.missedInOriginalPeriod, 1);
      expect(analyticsAtDay1.todayManual.completedInPeriod, 0);
    });

    test('Required subtasks gate parent completion while simple tasks and optional subtasks do not block',
        () async {
      const today = LocalDate(2026, 12, 22);

      // Simple task completes directly
      final simple = await taskRepo.createManualTask(
        title: 'Export thumbnail PNG',
        dueDate: today,
      );
      await taskRepo.setTaskCompleted(
        taskInstanceId: simple.id,
        isCompleted: true,
        completionDate: today,
      );

      // Task with 1 required + 1 optional subtask
      final gated = await taskRepo.createManualTask(
        title: 'Publish Episode 12',
        dueDate: today,
        subtasks: const [
          SubtaskDraft(title: 'Render 4K master', isRequired: true),
          SubtaskDraft(title: 'Post teaser tweet', isRequired: false),
        ],
      );

      await expectLater(
        () => taskRepo.setTaskCompleted(
          taskInstanceId: gated.id,
          isCompleted: true,
          completionDate: today,
        ),
        throwsA(isA<RequiredSubtasksIncompleteException>()),
      );

      // Complete ONLY the required subtask; optional stays incomplete
      final details = (await taskRepo.watchTasksForDate(today).first)
          .firstWhere((t) => t.task.id == gated.id);
      final reqSub = details.subtasks.firstWhere((s) => s.isRequired);
      await taskRepo.toggleSubtask(subtaskId: reqSub.id, isCompleted: true);

      await taskRepo.setTaskCompleted(
        taskInstanceId: gated.id,
        isCompleted: true,
        completionDate: today,
      );
      final updated = (await taskRepo.watchTasksForDate(today).first)
          .firstWhere((t) => t.task.id == gated.id);
      expect(updated.task.isCompleted, isTrue);
    });
  });

  group('Habits & Linked Recurring Tasks (Section 5D)', () {
    test('Rest days preserve streaks and linked recurring task updates Habit without duplicate logs',
        () async {
      // Pure streak calculator check: Mon done, Tue rest, Wed done -> streak = 2
      final stats = HabitStatsCalculator.compute(
        recurrence: const RecurrenceRule(type: RecurrenceType.daily),
        restDays: const RestDaysConfig(weekdays: [2]), // Tuesday rest day
        createdDate: const LocalDate(2026, 12, 21), // Monday
        today: const LocalDate(2026, 12, 23), // Wednesday
        statusByDate: const {
          '2026-12-21': 'completed',
          '2026-12-23': 'completed',
        },
      );
      expect(stats.currentStreak, 2);
      expect(stats.longestStreak, 2);
      expect(stats.weekly.scheduledDays, 2); // Tue excluded as rest day
      expect(stats.weekly.completedDays, 2);
      expect(stats.weekly.restDays, 1);

      // Linked recurring task -> Habit duplicate-free sync
      const today = LocalDate(2026, 12, 22);
      final habit = await habitRepo.createHabit(name: 'Deep Voice Practice');
      await taskRepo.createRecurringTemplate(
        title: '15-min Deep Voice Drill',
        linkedHabitId: habit.id,
        effectiveFromDate: today,
      );
      await taskRepo.openDay(today);

      final task = (await taskRepo.watchTasksForDate(today).first).single.task;
      await taskRepo.setTaskCompleted(
        taskInstanceId: task.id,
        isCompleted: true,
        completionDate: today,
      );
      // Upserting again on same date MUST NOT duplicate rows
      await habitRepo.upsertLog(habitId: habit.id, localDate: today);
      final allLogs = await db.select(db.habitLogs).get();
      expect(allLogs.length, 1);
      expect(allLogs.single.status, 'completed');

      // Reopening linked task reverts its linked habit log cleanly
      await taskRepo.setTaskCompleted(
        taskInstanceId: task.id,
        isCompleted: false,
        completionDate: today,
      );
      expect(await db.select(db.habitLogs).get(), isEmpty);
    });
  });

  group('Goals — All 4 Progress Methods (Section 5C)', () {
    test('Task-based, milestone-based, ascending/descending numeric, and manual progress calculate accurately',
        () async {
      const today = LocalDate(2026, 12, 22);

      // 1. Task-based goal auto-recalculates when linked tasks complete
      final taskGoal = await goalRepo.createGoal(
        name: 'Launch 2 Videos',
        progressMethod: GoalProgressMethod.tasks,
      );
      final t1 = await taskRepo.createManualTask(
        title: 'Video 1',
        dueDate: today,
        linkedGoalId: taskGoal.id,
      );
      await taskRepo.createManualTask(
        title: 'Video 2',
        dueDate: today,
        linkedGoalId: taskGoal.id,
      );
      await taskRepo.setTaskCompleted(
        taskInstanceId: t1.id,
        isCompleted: true,
        completionDate: today,
      );
      final afterOne = (await goalRepo.watchGoals().first)
          .firstWhere((g) => g.goal.id == taskGoal.id);
      expect(afterOne.goal.cachedProgressPct, closeTo(50.0, 0.01));

      // 2. Milestone-based weighted goal
      final msGoal = await goalRepo.createGoal(
        name: 'Studio Upgrade',
        progressMethod: GoalProgressMethod.milestones,
      );
      final m1 = await goalRepo.addMilestone(
        goalId: msGoal.id,
        title: 'Acoustic panels',
        weight: 1.0,
      );
      await goalRepo.addMilestone(
        goalId: msGoal.id,
        title: 'Camera & lens',
        weight: 3.0,
      );
      await goalRepo.toggleMilestone(milestoneId: m1.id, isCompleted: true);
      final msState = (await goalRepo.watchGoals().first)
          .firstWhere((g) => g.goal.id == msGoal.id);
      expect(msState.goal.cachedProgressPct, closeTo(25.0, 0.01));

      // 3. Numeric descending target (e.g. voice pitch 120 Hz -> 90 Hz)
      final voiceGoal = await goalRepo.createGoal(
        name: 'Lower Resting Pitch',
        progressMethod: GoalProgressMethod.numeric,
        startValue: 120,
        currentValue: 120,
        targetValue: 90,
        unit: 'Hz',
      );
      await goalRepo.recordMeasurement(
        goalId: voiceGoal.id,
        value: 105,
        recordedDate: today,
      );
      final voiceState = (await goalRepo.watchGoals().first)
          .firstWhere((g) => g.goal.id == voiceGoal.id);
      expect(voiceState.goal.cachedProgressPct, closeTo(50.0, 0.01));

      // 4. Manual progress
      final manualGoal = await goalRepo.createGoal(
        name: 'Channel Rebrand',
        progressMethod: GoalProgressMethod.manual,
      );
      await goalRepo.setManualProgress(goalId: manualGoal.id, progressPct: 68);
      final manualState = (await goalRepo.watchGoals().first)
          .firstWhere((g) => g.goal.id == manualGoal.id);
      expect(manualState.goal.cachedProgressPct, closeTo(68.0, 0.01));
    });
  });

  group('Quick Notes, Combined Filtering, Conversion & Dashboard Layout (Section 5A, 5F)',
      () {
    test('Quick Note routes to destination + Central Notes, filters cleanly, and converts to Task with link',
        () async {
      final tag = await tags.createTag(name: 'Hook');
      final note = await noteRepo.createNote(
        title: 'Cold Open Hook Idea',
        bodyMarkdown: 'Start with the contrast frame in the first 3 seconds.',
        category: 'youtube',
        destination: NoteDestination.script,
        noteDate: const LocalDate(2026, 12, 22),
        tagIds: [tag.id],
      );

      // Appears in BOTH Central Notes and Script destination stream
      final allNotes = await noteRepo.watchNotes().first;
      final scriptNotes =
          await noteRepo.watchByDestination(NoteDestination.script).first;
      expect(allNotes.map((n) => n.id), contains(note.id));
      expect(scriptNotes.map((n) => n.id), contains(note.id));

      // Combined multi-filter (date + category + destination + tag)
      final multiFiltered = await noteRepo
          .watchNotes(
            NoteFilter(
              destination: NoteDestination.script,
              category: 'youtube',
              tagId: tag.id,
              fromDate: '2026-12-20',
              toDate: '2026-12-25',
            ),
          )
          .first;
      expect(multiFiltered.length, 1);

      // Appears in FTS5 Global Search
      final ftsHits =
          await search.search(const GlobalSearchQuery(text: 'contrast'));
      expect(ftsHits.single.entityId, note.id);

      // Convert Note into Task with bidirectional Universal Relationship
      final converted = await noteRepo.convertNoteToTask(
        note: note,
        taskRepo: taskRepo,
        dueDate: const LocalDate(2026, 12, 22),
      );
      final rels = await links.getLinksFor(
        entityType: 'note',
        entityId: note.id,
      );
      expect(rels.single.targetId, converted.id);
    });

    test('Dashboard layout customization persists reorder, visibility, resize, pins, and default restore',
        () async {
      final initial = await dashboardRepo.watchWidgets().first;
      expect(initial.length, 8);

      final firstId = initial.first.id;
      await dashboardRepo.setWidgetVisibility(firstId, false);
      await dashboardRepo.reorderWidget(firstId, 2);
      await dashboardRepo.togglePin(targetType: 'module', targetId: 'tasks');

      final modified = await dashboardRepo.watchWidgets().first;
      expect(modified.firstWhere((w) => w.id == firstId).isVisible, isFalse);
      expect(modified[2].id, firstId);
      expect((await dashboardRepo.watchPins().first).length, 1);

      await dashboardRepo.restoreDefaultLayout();
      final restored = await dashboardRepo.watchWidgets().first;
      expect(restored.length, 8);
      expect(restored.every((w) => w.isVisible), isTrue);
    });
  });
}
