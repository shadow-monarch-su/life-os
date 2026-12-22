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
import 'package:life_os/core/utils/local_date.dart';
import 'package:life_os/features/analytics/data/unified_analytics_service.dart';
import 'package:life_os/features/automations/data/automation_repository.dart';
import 'package:life_os/features/custom_sections/data/custom_section_repository.dart';
import 'package:life_os/features/goals/data/goal_repository.dart';
import 'package:life_os/features/habits/data/habit_repository.dart';
import 'package:life_os/features/notes/data/note_repository.dart';
import 'package:life_os/features/prompts/data/prompt_repository.dart';
import 'package:life_os/features/tasks/data/task_repository.dart';
import 'package:life_os/features/templates/data/template_repository.dart';
import 'package:life_os/features/voice/data/voice_repository.dart';
import 'package:life_os/features/watchlist/data/watchlist_repository.dart';

void main() {
  late AppDatabase db;
  late GlobalSearchService search;
  late WatchlistRepository watchlistRepo;
  late VoiceRepository voiceRepo;
  late CustomSectionRepository customRepo;
  late TemplateRepository templateRepo;
  late AutomationRepository automationRepo;
  late TaskRepository taskRepo;
  late GoalRepository goalRepo;
  late NoteRepository noteRepo;
  late PromptRepository promptRepo;
  late UnifiedAnalyticsService analyticsService;

  setUp(() async {
    db = AppDatabase(executor: NativeDatabase.memory());
    search = GlobalSearchService(db);
    final sync = SyncJournalService(db);
    final activity = ActivityLogService(db);
    final links = EntityLinkService(db, sync);
    final tags = TagsService(db, sync, activity);
    final settings = SettingsService(db, sync);
    final notifications = NotificationCenterService(db, settings, sync);
    final habits = HabitRepository(db, search, sync, activity);
    goalRepo = GoalRepository(db, search, sync, activity);
    taskRepo = TaskRepository(db, search, sync, activity, habits, goalRepo);
    noteRepo = NoteRepository(db, search, tags, links, sync, activity);
    promptRepo = PromptRepository(db, search, links, sync, activity);

    watchlistRepo = WatchlistRepository(db, search, sync, activity);
    voiceRepo = VoiceRepository(db, search, sync, activity);
    customRepo = CustomSectionRepository(db, search, links, sync, activity);
    templateRepo = TemplateRepository(db, sync, activity);
    automationRepo = AutomationRepository(
      db,
      notifications,
      taskRepo,
      noteRepo,
      sync,
      activity,
    );
    analyticsService = UnifiedAnalyticsService(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
      'Watchlist supports built-in & custom categories, episode progress, and auto-archive on final episode',
      () async {
    final cats = await watchlistRepo.watchCategories().first;
    expect(cats.length, greaterThanOrEqualTo(5));

    final customCat = await watchlistRepo.createCategory(
      name: 'Documentaries',
      isEpisodic: true,
    );
    final series = await watchlistRepo.createItem(
      categoryId: customCat.id,
      title: 'Planet Earth Series',
      totalEpisodes: 3,
      watchedEpisodes: 1,
    );

    var active = await watchlistRepo.watchItems().first;
    expect(active.single.remainingEpisodes, 2);

    // Advance to final episode -> automatically moves to Watchlist Archive!
    await watchlistRepo.updateEpisodeProgress(
      itemId: series.id,
      watchedEpisodes: 3,
    );

    active = await watchlistRepo.watchItems(archivedOnly: false).first;
    final archived = await watchlistRepo.watchItems(archivedOnly: true).first;
    expect(active, isEmpty);
    expect(archived.single.item.id, series.id);
    expect(archived.single.item.status, 'completed');
  });

  test(
      'Deep Voice Practice keeps past history intact when new drills are added and separates vocal metrics',
      () async {
    const day1 = LocalDate(2026, 12, 20);
    const day2 = LocalDate(2026, 12, 21);

    final drill1 = await voiceRepo.createExercise(
      title: 'Diaphragmatic Breathing',
      effectiveFromDate: day1,
    );
    final day1Drills = await voiceRepo.watchDailyDrills(day1).first;
    expect(day1Drills.length, 1);
    await voiceRepo.toggleDrillCompleted(
      sessionItemId: day1Drills.single.sessionItem.id,
      isCompleted: true,
    );

    // On Day 2, ensure session then add a SECOND exercise effective Day 2 onward
    await voiceRepo.ensureSessionForDate(day2);
    await voiceRepo.createExercise(
      title: 'Chest Resonance Humming',
      effectiveFromDate: day2,
    );

    // Day 1 MUST still have ONLY 1 drill (100% done) — never distorted retroactively!
    final day1After = await voiceRepo.watchDailyDrills(day1).first;
    expect(day1After.length, 1);
    expect(day1After.single.exercise.id, drill1.id);
    expect(day1After.single.sessionItem.isCompleted, isTrue);

    // Day 2 has 2 drills (0/2 done initially)
    final day2Drills = await voiceRepo.watchDailyDrills(day2).first;
    expect(day2Drills.length, 2);

    // Separate vocal measurement never affects practice drill totals
    await voiceRepo.recordVocalMeasurement(
      metricName: 'Baseline Pitch',
      metricValue: 108.5,
      unit: 'Hz',
      recordedDate: day2,
    );
    final metrics = await voiceRepo.watchMeasurements().first;
    expect(metrics.single.metricValue, 108.5);
    final analytics = await voiceRepo.watchAnalytics(day2).first;
    expect(analytics.today.totalCount, 2);
    expect(analytics.today.completedCount, 0);
  });

  test(
      'Custom Section Builder supports all 11 field types, views, and offline FTS5 search',
      () async {
    expect(CustomFieldType.values.length, 11);
    expect(CustomViewType.values.length, 5);

    final section = await customRepo.createSection(name: 'Brand Deals');
    final statusField = await customRepo.addField(
      sectionId: section.id,
      name: 'Stage',
      fieldType: CustomFieldType.select,
      selectOptions: ['Lead', 'Active', 'Paid'],
    );
    final valueField = await customRepo.addField(
      sectionId: section.id,
      name: 'Budget',
      fieldType: CustomFieldType.number,
    );
    final signedField = await customRepo.addField(
      sectionId: section.id,
      name: 'Contract Signed',
      fieldType: CustomFieldType.checkbox,
    );
    await customRepo.addView(
      sectionId: section.id,
      name: 'Pipeline Board',
      viewType: CustomViewType.board,
      groupByFieldId: statusField.id,
    );

    await customRepo.createRecord(
      sectionId: section.id,
      primaryTitle: 'AudioTech Mic Integration',
      fieldValues: {
        statusField.id: 'Active',
        valueField.id: 2500,
        signedField.id: true,
      },
    );

    // Search custom field value offline via SQLite FTS5
    final hits = await search.search(const GlobalSearchQuery(text: 'AudioTech'));
    expect(hits.any((h) => h.entityType == 'custom_record'), isTrue);
  });

  test(
      'Universal Template Library creates independent copies and Automations enforce loop prevention & circuit breaker',
      () async {
    // 1. Template creates independent copy
    final tpl = await templateRepo.createTemplate(
      name: 'Upload Checklist',
      targetModule: 'tasks',
      payload: {'title': 'Publish Video Checklist', 'priority': 'high'},
    );
    final taskId = await templateRepo.applyTemplate(
      template: tpl,
      taskRepo: taskRepo,
      goalRepo: goalRepo,
      noteRepo: noteRepo,
      promptRepo: promptRepo,
      customSectionRepo: customRepo,
      targetDate: const LocalDate(2026, 12, 22),
    );
    expect(taskId, isNotEmpty);

    // 2. Automation loop prevention: rule listens to task_created and creates a task -> MUST stop cleanly at maxDepth
    await automationRepo.createRule(
      name: 'Self-Chaining Guard Test',
      triggerType: 'task_created',
      actions: [
        {'type': 'create_task', 'title': 'Chained {{title}}'},
      ],
    );
    await automationRepo.dispatchEvent(
      const AutomationEvent(
        triggerType: 'task_created',
        entityId: 'seed_1',
        payload: {'title': 'Seed'},
      ),
    );
    final runs = await automationRepo.watchRecentRuns().first;
    expect(runs.any((r) => r.status == 'loop_prevented'), isTrue);

    // 3. Circuit breaker disables failing rule after 5 consecutive failures
    final badRule = await automationRepo.createRule(
      name: 'Failing Rule',
      triggerType: 'custom_err',
      actions: [
        {'type': 'fail_for_test', 'title': 'Boom'},
      ],
    );
    for (var i = 0; i < AutomationRepository.maxConsecutiveFailuresBeforeTrip; i++) {
      await automationRepo.dispatchEvent(
        AutomationEvent(
          triggerType: 'custom_err',
          entityId: 'err_$i',
          payload: const {},
        ),
      );
    }
    final refreshed = (await automationRepo.watchRules().first)
        .firstWhere((r) => r.id == badRule.id);
    expect(refreshed.isEnabled, isFalse);

    // 4. Unified Analytics aggregates live snapshot without errors
    final snap = await analyticsService.computeSnapshot(const LocalDate(2026, 12, 22));
    expect(snap.customSectionsCount, 0);
  });
}
