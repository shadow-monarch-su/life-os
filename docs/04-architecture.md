# Life OS — System Architecture, Database Schema, Sync Protocol & Security Threat Model

> **Document Role:** Phase 2 canonical architecture specification covering modular structure, database schema (v1), module dependency boundaries, backup/incremental sync protocol, and security threat model.
>
> **Last Updated:** 2026-12-22

---

## 1. Architectural Style: Modular Clean Architecture

Life OS uses a **feature-first Modular Clean Architecture** with strict unidirectional dependency rules:

- **`core/`** — Design system tokens, Liquid Glass primitives, Drift SQLite engine, shared services (Search FTS5, Tags, Relationships, Archive/Trash, Activity Log, Notifications, Templates, Automations, Attachments, Crypto, Cloud Sync), routing shell, and base domain contracts.
- **`features/<module>/`** — Each built-in module and the Custom Section Builder is an isolated package-like directory split into:
  - `domain/` — Immutable entity models, repository interfaces, pure Dart business logic (e.g., recurring task generator, missed-task carry-forward engine, goal progress calculator, habit streak calculator, voice progress calculator). **Zero Flutter UI imports.**
  - `data/` — Drift DAOs, table mappings, repository implementations, search-index & sync-journal hooks.
  - `presentation/` — Riverpod 3.5 `@riverpod` notifiers/providers and adaptive Android/Windows screens & widgets.

### Module Dependency Diagram

```mermaid
flowchart LR
    APP["App Shell & Adaptive Navigation (GoRouter 18)"]

    subgraph Core["Core Foundation & Shared Services"]
        DS["Design System (Liquid Glass + Light/Dark Tokens)"]
        DB["Local SQLite Engine (Drift 2.36 + FTS5 + WAL)"]
        SRV["Shared Services (Search, Tags, Links, Trash, Activity, Notifications, Templates, Automations, Attachments)"]
        SEC["Vault Crypto Engine (Argon2id via sodium_libs + AES-256-GCM)"]
        SYNC["Sync & Backup Coordinator (Change Journal + Google Drive API)"]
    end

    subgraph Productivity["Core Productivity Modules"]
        DASH["Dashboard"]
        TASKS["Tasks & Today"]
        GOALS["Goals"]
        HABITS["Habits"]
        NOTES["Quick Notes & Notes"]
    end

    subgraph Creator["Creator Modules"]
        STUDIO["Content Studio (Channels, Titles, Scripts, Library)"]
        PROMPTS["Prompt Library"]
    end

    subgraph Advanced["Advanced Modules"]
        WATCH["Watchlist"]
        VOICE["Deep Voice Practice"]
        CUSTOM["Custom No-Code Section Builder"]
        ANALYTICS["Unified Analytics"]
    end

    APP --> DS
    APP --> Productivity
    APP --> Creator
    APP --> Advanced

    Productivity --> DS
    Productivity --> SRV
    Productivity --> DB

    Creator --> DS
    Creator --> SRV
    Creator --> DB

    Advanced --> DS
    Advanced --> SRV
    Advanced --> DB

    SRV --> DB
    SYNC --> DB
    SYNC --> SEC
    DASH -.reads streams via interfaces.-> TASKS
    DASH -.reads streams via interfaces.-> GOALS
    DASH -.reads streams via interfaces.-> HABITS
    DASH -.reads streams via interfaces.-> STUDIO
    DASH -.reads streams via interfaces.-> NOTES
    TASKS -.updates via domain event/service.-> HABITS
    TASKS -.updates via domain event/service.-> GOALS
    NOTES -.routes via destination contract.-> STUDIO
    NOTES -.routes via destination contract.-> PROMPTS
    NOTES -.routes via destination contract.-> CUSTOM
    ANALYTICS -.reads read-only aggregates.-> DB
```

**Strict Boundary Rule:** Feature modules never import another feature's `data/` or `presentation/` layer directly. Cross-module interactions (e.g., completing a task updating a habit or goal, or a Quick Note creating/linking a Script/Title/Prompt/Custom Record) communicate solely through **versioned domain contracts** in `core/contracts/` or shared services (`AutomationEngine`, `EntityLinkService`, `DomainEventBus`).

---

## 2. Initial Repository & Project Directory Structure

```text
life_os/
├── .github/workflows/
│   ├── ci.yml                         # Format, analyze, test, Android & Windows build checks
│   └── release.yml                    # Tag-triggered Android APK + Windows installer Releases
├── assets/
│   └── fonts/                         # Bundled offline Inter Variable font (OFL-1.1)
├── docs/
│   ├── 01-prd-and-requirements-checklist.md
│   ├── 02-decision-log.md
│   ├── 03-risk-register.md
│   └── 04-architecture.md
├── lib/
│   ├── main.dart                      # App bootstrap, ProviderScope, error boundary
│   ├── app/
│   │   ├── life_os_app.dart           # Theme wiring, App Lock gate, WindowManager setup
│   │   ├── router.dart                # Typed GoRouter 18 routes & stateful ShellRoute
│   │   └── shell/                     # Adaptive Android Floating Glass Bar + Windows Glass Rail
│   ├── core/
│   │   ├── contracts/                 # Versioned cross-module domain interfaces & events
│   │   ├── database/
│   │   │   ├── app_database.dart      # Central @DriftDatabase class + WAL/FK pragmas
│   │   │   ├── migrations/            # Versioned schema steps + pre-migration safety backup
│   │   │   └── tables/                # Strongly typed Drift table definitions by domain
│   │   ├── design_system/
│   │   │   ├── tokens/                # Colors, Spacing (4dp), Radii, Typography, Motion
│   │   │   ├── theme/                 # Light & Dark ThemeData + LifeOsThemeExtension
│   │   │   └── components/            # LiquidGlassSurface, GlassNavBar, Cards, Progress, Chips
│   │   ├── services/
│   │   │   ├── search/                # Offline FTS5 SearchService
│   │   │   ├── tags/                  # Global & section-scoped TagsService
│   │   │   ├── relationships/         # Universal 1:1, 1:N, M:N EntityLinkService
│   │   │   ├── trash/                 # Soft-delete, 6-month retention & auto-purge service
│   │   │   ├── activity/              # Significant action ActivityLogService
│   │   │   ├── notifications/         # Offline NotificationCenter + Android/Windows local alerts
│   │   │   ├── templates/             # Universal TemplateLibraryService
│   │   │   ├── automations/           # Trigger -> Conditions -> Actions engine w/ loop guard
│   │   │   ├── attachments/           # Content-addressed local file & audio attachment store
│   │   │   ├── security/              # VaultCryptoEngine (Argon2id + AES-256-GCM) & AppLockService
│   │   │   └── sync/                  # SyncJournal, GoogleAuthService, DriveClient, ConflictResolver
│   │   └── utils/                     # LocalDate (YYYY-MM-DD), HLC clock, UUIDv7, Result<T>
│   └── features/
│       ├── dashboard/                 # domain / data / presentation
│       ├── tasks/                     # Today, recurring templates, carry-forward, subtasks, focus
│       ├── goals/                     # 4 progress methods, milestones, measurements
│       ├── habits/                    # Library, streaks, rest days, linked tasks
│       ├── notes/                     # Global Quick Note + Central Notes + destination routing
│       ├── content_studio/            # Dynamic channels, Titles, Scripts, Library, Pipeline
│       ├── prompt_library/            # Prompts, versions, platforms, attachments
│       ├── watchlist/                 # Categories, episodes, seasons, custom fields, archive
│       ├── deep_voice/                # Exercises, daily records, recordings, measurements
│       ├── custom_sections/           # No-code section/field/view builder + record engine
│       ├── analytics/                 # Unified productivity, habit, content & voice stats
│       └── settings/                  # Appearance, App Lock, Backup/Sync, Import/Export, About
└── test/
    ├── unit/                          # Domain calculators, crypto, HLC, automations
    ├── database/                      # Drift schema, migrations, FTS5, triggers, sync journal
    ├── widget/                        # Design system, adaptive phone/desktop layouts, flows
    └── integration/                   # Offline E2E, two-password backup/restore, multi-device sync
```

---

## 3. Database Schema Architecture (SQLite + Drift v1)

### Universal Column Conventions

Every user-owned entity table includes:
- `id TEXT PRIMARY KEY` (UUIDv7 — globally unique across devices, roughly time-ordered)
- `created_at TEXT NOT NULL` (UTC ISO-8601)
- `updated_at TEXT NOT NULL` (UTC ISO-8601)
- `archived_at TEXT NULL` (non-null = in module Archive; **separate from Trash**)
- `deleted_at TEXT NULL` (non-null = in Trash; auto-purged after 180 days)
- `sync_version INTEGER NOT NULL DEFAULT 1` (incremented on every local/remote edit)
- `last_modified_by TEXT NOT NULL` (`device_id`)

Calendar-day records (`task_instances`, `habit_logs`, `voice_session_items`, `day_activations`) use `local_date TEXT NOT NULL` (`YYYY-MM-DD`) so timezone travel and DST changes never shift historical days.

### Entity-Relationship Diagram (Schema v1)

```mermaid
erDiagram
    TASK_TEMPLATES ||--o{ TASK_INSTANCES : generates
    TASK_INSTANCES ||--o{ TASK_SUBTASKS : contains
    TASK_INSTANCES ||--o{ TASK_POSTPONEMENTS : tracks_carryover
    TASK_INSTANCES }o--o| HABITS : optionally_links
    TASK_INSTANCES }o--o| GOALS : optionally_links
    FOCUS_SESSIONS }o--o| TASK_INSTANCES : focuses_on
    FOCUS_SESSIONS }o--o| GOALS : advances

    GOALS ||--o{ GOAL_MILESTONES : has
    GOALS ||--o{ GOAL_MEASUREMENTS : logs
    HABITS ||--o{ HABIT_LOGS : records

    CHANNELS ||--o{ CONTENT_TITLES : owns
    CHANNELS ||--o{ CONTENT_SCRIPTS : owns
    CONTENT_TITLES ||--o{ CONTENT_SCRIPTS : develops_into
    CONTENT_PIPELINE_STAGES ||--o{ CONTENT_SCRIPTS : tracks_stage

    NOTES }o--o| CONTENT_SCRIPTS : routes_to
    NOTES }o--o| CONTENT_TITLES : routes_to
    NOTES }o--o| PROMPTS : routes_to
    NOTES }o--o| CUSTOM_RECORDS : routes_to

    PROMPTS ||--o{ PROMPT_VERSIONS : versions

    WATCHLIST_CATEGORIES ||--o{ WATCHLIST_ITEMS : classifies
    WATCHLIST_ITEMS ||--o{ WATCHLIST_SEASONS : tracks

    VOICE_GOALS ||--o{ VOICE_EXERCISES : defines
    VOICE_EXERCISES ||--o{ VOICE_SESSION_ITEMS : generates_daily
    VOICE_GOALS ||--o{ VOICE_MEASUREMENTS : tracks_improvement

    CUSTOM_SECTIONS ||--o{ CUSTOM_FIELDS : defines
    CUSTOM_SECTIONS ||--o{ CUSTOM_RECORDS : stores
    CUSTOM_SECTIONS ||--o{ CUSTOM_VIEWS : configures

    TAGS ||--o{ ENTITY_TAGS : tags
    ENTITY_LINKS }o--|| SEARCH_INDEX : indexed_by
```

### Complete Table Catalog (v1)

1. **System & Workspace Shell**
   - `app_settings` (`key`, `value_json`, `updated_at`) — theme mode, quiet hours, default pipeline, backup schedule, reduce transparency.
   - `device_identity` (`device_id`, `device_name`, `platform`, `created_at`).
   - `dashboard_widgets` (`id`, `widget_type`, `title`, `grid_order`, `col_span`, `row_span`, `config_json`, `is_visible`).
   - `navigation_pins` (`id`, `target_type`, `target_id`, `sort_order`).
2. **Task Management & Focus**
   - `day_activations` (`local_date PK`, `opened_at`) — enforces "Today is empty until user opens it", then generates recurring instances + carried-over manual tasks idempotently.
   - `task_templates` (`id`, `title`, `description`, `priority`, `category`, `recurrence_json`, `default_subtasks_json`, `linked_habit_id`, `linked_goal_id`, `effective_from_date`, `is_active`, standard audit cols).
   - `task_instances` (`id`, `template_id NULL`, `is_recurring`, `title`, `description`, `priority`, `category`, `original_due_date`, `current_display_date`, `completed_at`, `completed_local_date`, `is_completed`, `linked_habit_id`, `linked_goal_id`, standard audit cols). *Unique partial index on `(template_id, original_due_date)` where `template_id IS NOT NULL AND deleted_at IS NULL` prevents duplicate recurring instances.*
   - `task_subtasks` (`id`, `task_instance_id FK`, `title`, `is_required`, `is_completed`, `sort_order`).
   - `task_postponements` (`id`, `task_instance_id FK`, `from_date`, `to_date`, `reason`, `recorded_at`).
   - `focus_sessions` (`id`, `task_instance_id NULL`, `goal_id NULL`, `started_at`, `ended_at`, `planned_minutes`, `actual_minutes`, `notes`, `status`).
3. **Goals**
   - `goals` (`id`, `name`, `description`, `start_date`, `target_date`, `priority`, `category`, `status`, `progress_method` [`tasks`|`milestones`|`numeric`|`manual`], `target_value`, `current_value`, `unit`, `manual_progress_pct`, `cached_progress_pct`, standard audit cols).
   - `goal_milestones` (`id`, `goal_id FK`, `title`, `target_date`, `weight`, `is_completed`, `completed_at`, `sort_order`).
   - `goal_measurements` (`id`, `goal_id FK`, `recorded_date`, `value`, `notes`, `created_at`).
4. **Habits**
   - `habits` (`id`, `name`, `description`, `category`, `recurrence_json`, `rest_days_json`, `target_per_period`, `color_token`, `icon_name`, standard audit cols).
   - `habit_logs` (`id`, `habit_id FK`, `local_date`, `status` [`completed`|`rest`|`skipped`], `source_task_instance_id NULL`, `notes`, standard audit cols). *`UNIQUE(habit_id, local_date)` guarantees completing a linked task never creates duplicate habit records.*
5. **Content Studio**
   - `channels` (`id`, `name`, `handle`, `description`, `niche`, `accent_color`, `sort_order`, standard audit cols).
   - `content_pipeline_stages` (`id`, `name`, `stage_key`, `sort_order`, `is_terminal_published`, `is_default`).
   - `content_titles` (`id`, `channel_id FK`, `title`, `priority`, `category`, `status`, `reference_links_json`, `notes_summary`, standard audit cols).
   - `content_scripts` (`id`, `channel_id FK`, `title_id NULL FK`, `script_title`, `priority`, `script_status` [`idea`|`draft`|`complete`], `pipeline_stage_id FK`, `body_markdown`, `reference_urls_json`, `source_descriptions`, `video_status` [`not_started`|`in_production`|`published`], `published_at`, standard audit cols).
6. **Quick Notes & Central Notes**
   - `notes` (`id`, `title`, `body_markdown`, `category`, `destination_type` [`general`|`script`|`title`|`prompt`|`custom_section`], `destination_target_id NULL`, `custom_section_id NULL`, `note_date`, `is_pinned`, standard audit cols).
7. **Prompt Library**
   - `prompts` (`id`, `title`, `description`, `purpose`, `instructions`, `main_prompt`, `target_platform` [`chatgpt`|`gemini`|`claude`|`universal`|custom], `notes`, `is_favorite`, `current_version_num`, standard audit cols).
   - `prompt_versions` (`id`, `prompt_id FK`, `version_num`, `main_prompt`, `instructions`, `change_note`, `created_at`).
8. **Watchlist**
   - `watchlist_categories` (`id`, `name`, `is_episodic`, `is_built_in`, `sort_order`).
   - `watchlist_items` (`id`, `category_id FK`, `title`, `url`, `total_episodes`, `watched_episodes`, `status` [`plan_to_watch`|`watching`|`on_hold`|`completed`], `rating`, `notes`, `custom_properties_json`, `completed_at`, standard audit cols).
   - `watchlist_seasons` (`id`, `watchlist_item_id FK`, `season_number`, `title`, `total_episodes`, `watched_episodes`).
9. **Deep Voice Practice**
   - `voice_goals` (`id`, `name`, `description`, `start_date`, `target_date`, `linked_goal_id NULL`, standard audit cols).
   - `voice_exercises` (`id`, `voice_goal_id NULL FK`, `title`, `description`, `duration_minutes`, `recurrence_json`, `effective_from_date`, `linked_task_template_id NULL`, `is_active`, standard audit cols).
   - `voice_session_items` (`id`, `exercise_id FK`, `local_date`, `is_completed`, `completed_at`, `notes`, `recording_attachment_id NULL`, standard audit cols). *`UNIQUE(exercise_id, local_date)`.*
   - `voice_measurements` (`id`, `voice_goal_id NULL FK`, `recorded_date`, `metric_name` [e.g. `fundamental_hz`, `resonance_score`, `clarity_score`], `metric_value`, `unit`, `notes`, `recording_attachment_id NULL`, standard audit cols).
10. **Custom No-Code Section Builder (Day-One Schema)**
    - `custom_sections` (`id`, `name`, `slug`, `description`, `icon_name`, `default_view_id`, `is_favorite`, `sort_order`, standard audit cols).
    - `custom_fields` (`id`, `section_id FK`, `name`, `field_type` [`text`|`long_text`|`number`|`date`|`checkbox`|`select`|`multi_select`|`url`|`files`|`images`|`relationship`], `config_json` [select options, target section/module, validation], `is_required`, `sort_order`, standard audit cols).
    - `custom_records` (`id`, `section_id FK`, `primary_title`, `values_json` [keyed by immutable `custom_fields.id`], standard audit cols).
    - `custom_views` (`id`, `section_id FK`, `name`, `view_type` [`list`|`gallery`|`table`|`calendar`|`board`], `filters_json`, `sorts_json`, `group_by_field_id NULL`, `visible_field_ids_json`, `sort_order`).
11. **Global Shared Services**
    - `tags` (`id`, `name`, `scope_module NULL` [null = global], `color_token`, standard audit cols).
    - `entity_tags` (`tag_id FK`, `entity_type`, `entity_id`, `created_at`, `PRIMARY KEY(tag_id, entity_type, entity_id)`).
    - `entity_links` (`id`, `source_type`, `source_id`, `target_type`, `target_id`, `relation_label`, `cardinality` [`one_to_one`|`one_to_many`|`many_to_many`], standard audit cols).
    - `attachments` (`id`, `entity_type`, `entity_id`, `file_name`, `mime_type`, `byte_size`, `sha256`, `local_rel_path`, `drive_file_id NULL`, `is_encrypted_remote`, standard audit cols).
    - `activity_logs` (`id`, `module`, `action`, `entity_type`, `entity_id`, `summary`, `metadata_json`, `occurred_at`).
    - `notifications` (`id`, `module`, `entity_type`, `entity_id`, `title`, `body`, `scheduled_for`, `snoozed_until`, `is_read`, `status` [`scheduled`|`delivered`|`dismissed`|`cancelled`], `os_notification_id`, `created_at`).
    - `templates` (`id`, `name`, `description`, `target_module`, `custom_section_id NULL`, `payload_json`, `category`, standard audit cols).
    - `automation_rules` (`id`, `name`, `description`, `is_enabled`, `trigger_type`, `trigger_config_json`, `conditions_json`, `actions_json`, `consecutive_failures`, standard audit cols).
    - `automation_runs` (`id`, `rule_id FK`, `trigger_entity_id`, `status` [`success`|`skipped`|`failed`|`loop_blocked`], `details`, `executed_at`).
    - `search_index` (**FTS5 virtual table**): `USING fts5(entity_type UNINDEXED, entity_id UNINDEXED, module UNINDEXED, category UNINDEXED, is_archived UNINDEXED, item_date UNINDEXED, title, body, custom_text, tags_text, tokenize='unicode61 remove_diacritics 2')`.
12. **Backup & Sync Infrastructure**
    - `sync_journal` (`seq INTEGER PRIMARY KEY AUTOINCREMENT`, `entry_id TEXT UNIQUE`, `device_id`, `hlc_ts`, `table_name`, `entity_id`, `op`, `base_version`, `new_version`, `changed_fields_json`, `uploaded_at NULL`).
    - `sync_peers` (`device_id PK`, `device_name`, `last_applied_seq`, `last_seen_at`).
    - `sync_conflicts` (`id`, `table_name`, `entity_id`, `local_payload_json`, `remote_payload_json`, `remote_device_id`, `detected_at`, `resolved_at NULL`, `resolution_strategy NULL`).
    - `backup_history` (`id`, `backup_type` [`auto_daily`|`manual`|`pre_migration`|`pre_restore`], `location` [`local`|`google_drive`], `file_name`, `drive_file_id NULL`, `format_version`, `byte_size`, `sha256`, `created_at`, `verified_at`).

---

## 4. Backup & Incremental Synchronization Flow

### Google Drive Visible Folder Layout (`drive.file` Scope)

```text
Google Drive /
└── Life OS/
    ├── Backups/
    │   ├── lifeos_backup_v1_2026-12-22T02-00-00Z_<device>.lifeos-backup
    │   └── manifest.json
    ├── Sync/
    │   ├── vault_header.json                 # Versioned crypto header + Key Slots A & B (never plaintext DEK)
    │   ├── devices/
    │   │   ├── <android_device_id>.json      # Latest uploaded seq + schema version
    │   │   └── <windows_device_id>.json
    │   └── deltas/
    │       ├── <device_id>_000001_000024.lifeos-delta
    │       └── ...
    └── Attachments/
        └── <sha256>.lifeos-blob              # Content-addressed AES-256-GCM encrypted files/audio
```

### Incremental Sync & Conflict Sequence

```mermaid
sequenceDiagram
    participant User as User (Android / Windows)
    participant LocalDB as Local SQLite + SyncJournal
    participant Crypto as VaultCryptoEngine (DEK)
    participant Drive as Google Drive (Life OS/Sync/)

    User->>LocalDB: Edit record offline
    LocalDB->>LocalDB: Commit row + append SyncJournal (seq N) + update FTS5
    Note over LocalDB: App stays 100% responsive offline

    User->>LocalDB: Trigger Sync Now (or background scheduler fires)
    LocalDB->>Drive: Fetch remote devices/*.json manifests
    Drive-->>LocalDB: Remote peer seqs (e.g. Windows has new deltas)
    LocalDB->>Drive: Download unseen *.lifeos-delta files
    LocalDB->>Crypto: Decrypt & verify GCM auth tag with DEK
    Crypto-->>LocalDB: Verified delta operations

    loop For each remote op in HLC order
        LocalDB->>LocalDB: Check local dirty state & base_version
        alt No conflicting unsynced local edits
            LocalDB->>LocalDB: Apply op idempotently inside SQLite transaction
        else Divergent concurrent edit detected
            LocalDB->>LocalDB: Preserve BOTH versions in sync_conflicts (zero data loss)
        end
    end

    LocalDB->>Crypto: Encrypt local unuploaded SyncJournal batch (seq M..N)
    Crypto-->>LocalDB: Authenticated .lifeos-delta blob
    LocalDB->>Drive: Upload delta file + update <this_device>.json manifest
    LocalDB->>LocalDB: Mark local journal rows uploaded_at = now
```

### Safe Restoration Protocol

1. User selects a local or Google Drive `.lifeos-backup` file and enters Password A **or** Password B.
2. App parses versioned header, runs Argon2id KDF in background Isolate, unwraps DEK from Slot A or Slot B, and decrypts the archive into an isolated staging directory (`restore_staging/`).
3. App verifies archive SHA-256 manifest, SQLite `PRAGMA integrity_check`, schema version compatibility, and attachment hashes. **If ANY check fails, staging is deleted and the live database is untouched.**
4. App creates a mandatory local **pre-restore safety backup** under `backups/safety_pre_restore_<timestamp>.lifeos-backup`.
5. App closes live Drift connections, atomically swaps the verified database & attachments into place, runs forward migrations if backup is from an older schema version, rebuilds FTS5 index if needed, logs the restore event in `activity_logs`, and reopens the workspace.

---

## 5. Security Architecture & Threat Model

### Encrypted Container Envelope (`format_version: 1`)

```json
{
  "magic": "LIFEOS_VAULT",
  "format_version": 1,
  "vault_id": "<uuid>",
  "cipher": "AES-256-GCM",
  "kdf": {
    "algorithm": "Argon2id",
    "version": 19,
    "memory_kib": 65536,
    "iterations": 3,
    "parallelism": 1
  },
  "key_slots": [
    {
      "slot_id": "A",
      "salt_b64": "<16-byte CSPRNG>",
      "nonce_b64": "<12-byte CSPRNG>",
      "wrapped_dek_b64": "<32-byte DEK + 16-byte GCM tag>"
    },
    {
      "slot_id": "B",
      "salt_b64": "<16-byte CSPRNG>",
      "nonce_b64": "<12-byte CSPRNG>",
      "wrapped_dek_b64": "<32-byte DEK + 16-byte GCM tag>"
    }
  ],
  "payload_nonce_b64": "<12-byte CSPRNG>",
  "payload_sha256": "<hex>"
}
```
*(Followed by binary length-prefixed AES-256-GCM ciphertext + 16-byte authentication tag, with header JSON bytes bound as AAD so tampering with KDF params or slots fails decryption immediately.)*

### Threat Model Matrix

| Threat | Attacker Capability | Life OS Mitigation | Residual Risk / Honest Boundary |
|---|---|---|---|
| **Compromised Google Drive account** | Full read/write/modify access to `Life OS/` folder | All backups, sync deltas, and attachments are AES-256-GCM encrypted client-side before upload. GCM tags + SHA-256 detect tampering before restore. | Metadata such as file sizes, upload timestamps, and `Life OS/` folder existence remain visible on Drive. Offline brute-force speed is bounded by Argon2id + **the weaker of Password A or Password B**. |
| **Public GitHub repo inspection** | Full read access to git history & source code | Zero personal data, DB files, keystores, or OAuth secrets committed (`.gitignore` + CI secret scanning). | Self-builders must configure their own OAuth Client ID if not using official signed releases. |
| **Casual local device access** | Someone picks up unlocked phone or Windows PC | Optional App Lock (separate PIN/password + OS Biometrics via `local_auth` + inactivity auto-lock). | App Lock is a convenience barrier, not full-disk encryption; relies on Android/Windows OS disk encryption (FBE/BitLocker) for physical forensic theft of an unlocked device. |
| **Corrupted backup or failed upgrade** | Truncated upload, disk full, or mid-migration crash | Mandatory pre-migration & pre-restore safety backups; staging verification + `PRAGMA integrity_check` before atomic swap. | If a user loses BOTH Password A and Password B, encrypted backups are cryptographically unrecoverable by design. |
| **Memory scraping / credential leakage** | Crash dumps or memory inspection | Never store plaintext passwords; zeroize key buffers via `sodium_libs` `SecureKey.dispose()`; store OAuth refresh tokens & local DEK cache (when unlocked) only in Android Keystore / Windows Credential Manager (`flutter_secure_storage`). | Compromised OS root/kernel malware on an unlocked device cannot be stopped by user-space encryption. |

---

## 6. Phased Implementation Plan (Phases 3–10)

| Phase | Concrete Engineering Deliverables | Exit Gate |
|---|---|---|
| **Phase 3 — Design System** | Bundled Inter Variable font, `lucide_icons_flutter`, Light & Dark color/spacing/radii/motion tokens, `LiquidGlassSurface`, buttons, cards, progress rings/bars, filter pills, interactive Light + Dark visual preview | Zero deprecated APIs; Light & Dark geometry identical; preview approved |
| **Phase 4 — Core Foundation** | Flutter project scaffold, Drift DB v1 + migration harness, adaptive Android/Windows app shell, GoRouter 18, Settings + Theme switcher, Global Search (FTS5), Tags, Trash (6-month retention), Activity Log, Notification Center core, App Lock | `flutter analyze` clean; DB & migration tests passing; Android APK compiles |
| **Phase 5 — Core Productivity** | Customizable Command Center Dashboard + Focus Sessions, Today & Task Management (recurring templates, missed-task rules, subtasks, recurring-only progress bar), Goals (all 4 progress methods), Habits (streaks, rest days, linked task auto-update), Global Quick Note & Central Notes | Full unit + DB + widget test suite passing offline |
| **Phase 6 — Creator Modules** | Dynamic Channels, Titles (gallery/list/filters), Scripts (markdown/links/attachments), Content Library (completed scripts → active, published → archive) + configurable Pipeline, Prompt Library (platforms, version history, favorites, archive) + Quick Note routing | End-to-end creator workflow tests passing |
| **Phase 7 — Advanced Modules** | Watchlist (dynamic categories, episodes/seasons, archive), Deep Voice Practice (daily exercises, progress periods, audio recordings, measurable improvement logs), Custom No-Code Section Builder (11 field types, 5 views), Universal Relationships, Templates, No-Code Automation Builder (with loop guard), Unified Analytics | Custom sections verified across Search, Tags, Links, Quick Notes & Templates |
| **Phase 8 — Backup, Sync & Security** | `VaultCryptoEngine` (Argon2id + AES-256-GCM + Two-Password DEK Slots), Google Drive `Life OS/` folder (`drive.file`), Android + Windows OAuth, Incremental Change Journal Sync, Non-Destructive Conflict Resolution UI, JSON/CSV/Encrypted Export & Safe Restore, WorkManager + Windows Scheduler | Two-password unlock, tamper rejection, multi-device conflict & restore tests pass |
| **Phase 9 — QA & Hardening** | Full offline test matrix, migration upgrade tests, 10k-record search/scroll performance audit, accessibility & text-scale audit, security negative tests | Zero P0/P1 defects; checklist 100% audited |
| **Phase 10 — Release** | GitHub Actions CI + Release workflows (`ubuntu-latest` Android APK + `windows-latest` installer), versioned release notes, installation & disaster-recovery docs | Signed release artifacts verified on GitHub Releases |
