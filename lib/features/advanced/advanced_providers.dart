import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/providers/core_providers.dart';
import '../analytics/data/unified_analytics_service.dart';
import '../automations/data/automation_repository.dart';
import '../custom_sections/data/custom_section_repository.dart';
import '../notes/data/note_repository.dart';
import '../productivity/productivity_providers.dart';
import '../templates/data/template_repository.dart';
import '../voice/data/voice_repository.dart';
import '../voice/domain/voice_stats_calculator.dart';
import '../watchlist/data/watchlist_repository.dart';

final watchlistRepositoryProvider = Provider<WatchlistRepository>((ref) {
  return WatchlistRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final voiceRepositoryProvider = Provider<VoiceRepository>((ref) {
  return VoiceRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final customSectionRepositoryProvider =
    Provider<CustomSectionRepository>((ref) {
  return CustomSectionRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(globalSearchServiceProvider),
    ref.watch(entityLinkServiceProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final templateRepositoryProvider = Provider<TemplateRepository>((ref) {
  return TemplateRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final automationRepositoryProvider = Provider<AutomationRepository>((ref) {
  return AutomationRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(notificationCenterServiceProvider),
    ref.watch(taskRepositoryProvider),
    ref.watch(noteRepositoryProvider),
    ref.watch(syncJournalServiceProvider),
    ref.watch(activityLogServiceProvider),
  );
});

final unifiedAnalyticsServiceProvider =
    Provider<UnifiedAnalyticsService>((ref) {
  return UnifiedAnalyticsService(ref.watch(appDatabaseProvider));
});

// -----------------------------------------------------------------------------
// Live Streams for Phase 7 Modules
// -----------------------------------------------------------------------------

final watchlistCategoriesProvider =
    StreamProvider<List<WatchlistCategory>>((ref) {
  return ref.watch(watchlistRepositoryProvider).watchCategories();
});

final voiceAnalyticsProvider = StreamProvider<VoicePracticeAnalytics>((ref) {
  final today = ref.watch(currentLocalDateProvider);
  return ref.watch(voiceRepositoryProvider).watchAnalytics(today);
});

final customSectionsProvider = StreamProvider<List<CustomSectionSchema>>((ref) {
  return ref.watch(customSectionRepositoryProvider).watchSections();
});

final routedCustomNotesProvider = StreamProvider<List<Note>>((ref) {
  return ref
      .watch(noteRepositoryProvider)
      .watchByDestination(NoteDestination.customSection);
});

final unifiedAnalyticsSnapshotProvider =
    StreamProvider<UnifiedAnalyticsSnapshot>((ref) {
  final today = ref.watch(currentLocalDateProvider);
  return ref.watch(unifiedAnalyticsServiceProvider).watchSnapshot(today);
});
