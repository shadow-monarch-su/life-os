# Life OS — Database & Migration Engineering Guide

> **Document Role:** Operational contract for modifying the local SQLite (Drift) schema safely across future releases without ever losing user data.
>
> **Last Updated:** 2026-12-22

---

## 1. Non-Negotiable Data-Safety Rules

1. **Local SQLite is the single source of truth.** Every core feature must function 100% offline.
2. **Never run destructive migrations.** Never drop user tables, truncate tables, or recreate tables without an explicit data-preserving copy step.
3. **Never bypass migrations.** Every structural schema change increments `AppDatabase.currentSchemaVersion` and ships a forward step migration.
4. **Automatic Pre-Migration Safety Backup.** Before `onUpgrade` runs any DDL change on an existing disk database, `AppDatabase` creates a standalone WAL-safe snapshot via `VACUUM INTO`, verifies `PRAGMA integrity_check`, hashes it with SHA-256, and logs it into `backup_histories`.
5. **Atomic Steps + Foreign Key Verification.** `onUpgrade` disables `PRAGMA foreign_keys` outside the transaction, executes upgrade steps inside `transaction(...)`, verifies `PRAGMA foreign_key_check` returns zero rows, and re-enables `PRAGMA foreign_keys = ON`.
6. **Archive vs. Trash Separation.** Module archives use `archived_at` (searchable, preserved indefinitely); Trash uses `deleted_at` (recoverable for 180 days, then auto-purged by `TrashService.purgeExpiredTrash`).

---

## 2. Schema Evolution Workflow (For Every Future Schema Bump)

When bumping `AppDatabase.currentSchemaVersion` from `N` to `N + 1`:

1. Update the relevant Drift table file in `lib/core/database/tables/`.
2. Regenerate Drift code:
   ```bash
   dart run build_runner build
   ```
3. Export the new versioned schema snapshot:
   ```bash
   dart run drift_dev schema dump lib/core/database/app_database.dart drift_schemas/
   ```
4. Generate step-by-step migration helpers and test snapshots:
   ```bash
   dart run drift_dev schema steps drift_schemas/ lib/core/database/schema_versions.dart
   dart run drift_dev schema generate --data-classes --companions drift_schemas/ test/database/generated_migrations/
   ```
5. Implement the non-destructive `fromNToNPlus1` migration inside `AppDatabase.runNonDestructiveUpgradeSteps`.
6. Add an automated migration test in `test/database/app_database_migration_test.dart` populating real rows at `vN`, running `verifier.migrateAndValidate(db, N + 1)`, and verifying 100% of user records survive.
7. Run `flutter analyze --fatal-infos && flutter test -r expanded`.

---

## 3. Baseline v1 Schema Coverage (46 Tables + FTS5)

- **System & Shell:** `app_settings`, `device_identities`, `dashboard_widgets`, `navigation_pins`
- **Productivity:** `day_activations`, `task_templates`, `task_instances`, `task_subtasks`, `task_postponements`, `focus_sessions`, `goals`, `goal_milestones`, `goal_measurements`, `habits`, `habit_logs`, `notes`
- **Creator:** `channels`, `content_pipeline_stages`, `content_titles`, `content_scripts`, `prompts`, `prompt_versions`
- **Personal:** `watchlist_categories`, `watchlist_items`, `watchlist_seasons`, `voice_goals`, `voice_exercises`, `voice_session_items`, `voice_measurements`
- **Custom No-Code Section Builder (Day-One):** `custom_sections`, `custom_fields`, `custom_records`, `custom_views`
- **Global Shared Services (Day-One):** `tags`, `entity_tags`, `entity_links`, `attachments`, `activity_logs`, `app_notifications`, `templates`, `automation_rules`, `automation_runs`, `search_index` (FTS5)
- **Sync & Backup Ledger (Day-One):** `sync_journal_entries`, `sync_peers`, `sync_conflicts`, `backup_histories`
