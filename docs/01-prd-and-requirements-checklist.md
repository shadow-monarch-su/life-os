# Life OS — PRD, Feature Specification & Requirements Coverage Checklist

> **Document Role:** Canonical Product Requirements Document (PRD), Feature Specification, and live Requirements Coverage Checklist. Every item tracks its exact implementation status (`[ ] Planned`, `[~] In Progress`, `[x] Implemented & Verified`) and target phase.
>
> **Last Updated:** 2026-12-22

---

## 1. Product Overview

- **Product Name:** Life OS
- **Primary User:** Full-time multi-channel YouTube creator managing daily operations, long-term personal goals, habits, deep-voice training, video content production across dynamic channels, notes, AI prompts, watchlist media, and future custom databases.
- **Primary Platforms:** Android (mobile/tablet) and Windows (desktop), architected for future platform expansion (Linux, macOS, iOS).
- **Architectural Mandate:** 100% offline-first with local SQLite as the single source of truth; zero mandatory paid backend servers; hybrid relational schema for built-in modules + flexible schema engine for Custom No-Code Sections from day one.
- **Visual Direction:** Apple-inspired iOS Liquid Glass design language adapted for Android and Windows, with matching Light and Dark geometry, restrained translucency reserved for navigation/controls/overlays, and quieter standard surfaces for content cards.

---

## 2. Requirements Coverage Checklist

Status legend: `[ ]` Planned · `[~]` In Progress · `[x]` Implemented & Tested

### 2.1 Offline-First & Platform Foundation (Sections 2–4, 9)

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `FND-01` | Local SQLite (Drift) is primary source of truth; all core modules operate 100% offline | Phase 4 | `[x]` | Verified via offline SQLite tests & real close/reopen restart persistence test |
| `FND-02` | Zero mandatory paid backend servers | All | `[x]` | Zero server endpoints; 100% local SQLite foundation verified |
| `FND-03` | Modular Clean Architecture (UI / Domain / Data separation per feature module) | Phase 4 | `[x]` | Enforced core/features modular layout + zero-warning `flutter analyze --fatal-infos` |
| `FND-04` | Versioned Drift database schema with forward migrations & pre-migration safety backup | Phase 4 | `[x]` | `drift_schema_v1.json`, `SchemaVerifier`, `VACUUM INTO` pre-migration backup & v1→v2 upgrade test passing |
| `FND-05` | Adaptive Android mobile UI + Windows desktop layout (never stretched mobile UI) | Phase 3–4 | `[x]` | Verified on 390px phone, 1280/1440px desktop widget tests + Android & Windows CI builds |
| `FND-06` | Public GitHub repository hygiene (no secrets, no personal DBs, no hardcoded OAuth keys) | Phase 1 / 10 | `[x]` | Strict `.gitignore` enforced; zero personal data or secrets committed |
| `FND-07` | Automated GitHub Releases distribution for Android APK + Windows desktop build | Phase 10 | `[x]` | Automated `.github/workflows/release.yml` building Android APK + Windows x64 ZIP + `SHA256SUMS.txt` on `v*` tags / manual dispatch |
| `FND-08` | Safe upgrades preserving all built-in records, custom sections, settings, and layouts | Phase 9–10 | `[x]` | Non-destructive v1→v2 upgrade + pre-migration `VACUUM INTO` safety backup + full encrypted backup/restore QA verified |

---

### 2.2 Built-In Modules (Section 5 A–J)

#### A. Dashboard (Command Center)

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `DSH-01` | Displays Today's tasks, daily progress, active goals, habit progress, focus sessions, content production overview, upcoming deadlines, quick notes, important reminders, recent activity | Phase 5–6 | `[x]` | Today, recurring ring, Goals, Habits, Focus timer, live Content Studio channels/library/published metrics, Quick Notes, and Reminders all bound live to Drift streams |
| `DSH-02` | Quick actions: Add task, Create note, Create goal, Add habit, Add content idea, Add title, Start focus session | Phase 5–6 | `[x]` | Global Quick Note (`Ctrl+N` / FAB), Tasks, Goals, Habits, Content Studio, Prompt Library, and Focus Session all live with zero dead buttons |
| `DSH-03` | Fully customizable: add, remove, rearrange, resize supported widgets, hide unused info | Phase 5 | `[x]` | Toggle visibility, reorder (`gridOrder`), and resize (`colSpan` 1↔2) live in Customize Dashboard and persisted in `dashboard_widgets` |
| `DSH-04` | Pin favorite built-in and custom modules to navigation / dashboard | Phase 4–7 | `[x]` | `DashboardRepository.togglePin`/`watchPins` persisted in `navigation_pins` + UI pin control on Watchlist & favorite toggle on Custom Sections |
| `DSH-05` | Restore default dashboard layout | Phase 5 | `[x]` | Single action resets `dashboard_widgets` to factory default seed safely (verified in DB tests) |

#### B. Task Management & Today

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `TSK-01` | Today view starts empty until user opens it, then generates appropriate daily instances on demand | Phase 5 | `[x]` | Opening Today on date `D` generates missing instances idempotently via `day_activations` (verified in DB + widget tests) |
| `TSK-02` | Supports recurring tasks, manual one-time tasks, due dates, priority, optional subtasks, descriptions, categories, tags, linked habits, linked goals, task history | Phase 5 | `[x]` | Full CRUD + relational persistence verified in `productivity_modules_test.dart` & `productivity_flow_widget_test.dart` |
| `TSK-03` | Reusable recurring task templates generate separate daily instances (`task_instances`) | Phase 5 | `[x]` | Editing a recurring template never mutates historical `task_instances` rows (verified in DB tests) |
| `TSK-04` | Missed recurring tasks stay incomplete in original day's history, do NOT carry forward, and generate fresh instances per schedule | Phase 5 | `[x]` | Multi-day clock-advance DB test verifies zero carry-over for missed recurring tasks |
| `TSK-05` | Missed manual one-time tasks automatically carry forward until completed, preserving original creation date, original due date, and postponement history (`task_postponements`) | Phase 5 | `[x]` | Clock-advance test verifies original due period records miss & actual completion period records completion |
| `TSK-06` | Daily recurring-task progress bar counts ONLY recurring tasks; manual tasks have separate analytics | Phase 5 | `[x]` | Domain, DB, and widget flow tests prove manual tasks never alter recurring progress ring |
| `TSK-07` | Weekly, monthly, and yearly task analytics without double-counting subtasks or carried-over tasks | Phase 5 / 7 | `[x]` | `TaskAnalyticsCalculator` verified across week/month/year rollovers with zero double-counting |
| `TSK-08` | Required subtasks gate parent task completion; simple tasks do not require subtasks | Phase 5 | `[x]` | `RequiredSubtasksIncompleteException` enforces gating when any `is_required = 1` subtask is incomplete |
| `TSK-09` | Focus sessions (Pomodoro / timer linked optionally to tasks/goals) surfaced on Dashboard | Phase 5 | `[x]` | Offline Dashboard Focus timer persists `focus_sessions` locally |

#### C. Goals

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `GOL-01` | Supports name, description, start date, target date, priority, category, status, progress, linked tasks, linked habits, milestones, measurements | Phase 5 | `[x]` | Full CRUD + milestones + measurements + archive/trash persisted locally |
| `GOL-02` | Four progress methods: (1) Task-based, (2) Milestone-based, (3) Numeric measurable targets, (4) Manual override | Phase 5 | `[x]` | `GoalProgressCalculator` + `GoalRepository` tests cover all 4 methods (ascending/descending numeric, edge cases) |
| `GOL-03` | Completing associated tasks/milestones/measurements automatically updates goal progress | Phase 5 | `[x]` | Reactive recalculation verified via live Drift `watchTables` streams & DB tests |

#### D. Habits

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `HAB-01` | Habit library, daily tracking, flexible recurrence (daily, weekdays, specific days, N/week), rest days | Phase 5 | `[x]` | `RecurrenceRule`, `RestDaysConfig`, and non-breaking rest days verified in DB & widget tests |
| `HAB-02` | Weekly, monthly, yearly statistics, completion history, current/longest streaks, progress indicators, habit notes | Phase 5 | `[x]` | `HabitStatsCalculator` verified across weekly/monthly/yearly periods and streaks |
| `HAB-03` | Recurring tasks can link to habits; completing a linked task auto-updates habit history without duplicate completions | Phase 5 | `[x]` | `UNIQUE(habit_id, local_date)` upsert + `syncFromLinkedTask` verified duplicate-free |

#### E. Content Studio

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `CNT-01` | Dynamic channel management (add, edit, archive, restore, channel info); zero hardcoded channels | Phase 6 | `[x]` | Zero hardcoded channels; adding a channel immediately updates all selectors, filters, and workflows (verified in `creator_modules_test.dart` & `creator_flow_widget_test.dart`) |
| `CNT-02` | Titles section: title, channel, priority, category, status, linked notes, reference links, creation date; gallery, list, and channel/status filters | Phase 6 | `[x]` | Full CRUD + Gallery/List views + channel filter + Quick Note promotion verified |
| `CNT-03` | Scripts section: script title, channel, priority, status, content, linked title, linked notes, reference URLs, source descriptions, attachments | Phase 6 | `[x]` | Full CRUD + content-addressed `AttachmentService` + Title sync + Quick Note promotion verified |
| `CNT-04` | Content Library: automatically surfaces completed scripts until video is published; moving published video archives it to Archive Content Library; channel filtering | Phase 6 | `[x]` | Active vs Published Archive Content Library transitions & restore verified in DB & widget tests |
| `CNT-05` | Configurable content pipeline (default: Idea → Title → Script → Recording → Editing → Thumbnail → Ready to Publish → Published) | Phase 6 | `[x]` | Add, rename, and reorder stages in `content_pipeline_stages` verified in DB tests |

#### F. Quick Notes & Central Notes

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `NOT-01` | Global Quick Note entry accessible from anywhere in the app (FAB / shortcut `Ctrl+N` / quick action) | Phase 5 | `[x]` | `showQuickNoteSheet` wired to FAB/Quick Actions, `Ctrl+N`, Dashboard, and Notes screen |
| `NOT-02` | Destination selector (Script, Title, Prompt, General Notes, any Custom Section); note appears in BOTH selected destination and central Notes | Phase 5–7 | `[x]` | Routed Quick Notes appear live in Titles, Scripts, Prompt Library, Custom Sections, and Central Notes with one-tap promotion |
| `NOT-03` | Central Notes supports combined multi-filtering (date + category + tags + destination), attachments, relationships, search, and conversion into other records | Phase 5 | `[x]` | Combined multi-filter queries + Note→Task & Note→Goal conversion with `EntityLink` verified in DB & widget tests |

#### G. Prompt Library

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `PRM-01` | Fields: title, description, purpose, instructions, main prompt, target AI platform (ChatGPT, Gemini, Claude, Universal + custom), tags, attachments, notes, favorites, archive | Phase 6 | `[x]` | Full CRUD, one-click clipboard copy, duplicate, attachments, favorite, archive/restore verified |
| `PRM-02` | Version history (`prompt_versions`) storing snapshots when main prompt changes | Phase 6 | `[x]` | Editing prompt creates immutable version snapshots + non-destructive restore verified in DB & widget tests |
| `PRM-03` | Quick Note routing directly into Prompt Library | Phase 6 | `[x]` | Quick Notes routed to `prompt` surface directly in Prompt Library & Central Notes |

#### H. Watchlist

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `WCH-01` | Built-in categories (Anime, Movies, Web series, K-dramas, Websites) + user-defined custom categories | Phase 7 | `[x]` | Seeded built-in categories + dynamic custom categories with episodic toggle verified |
| `WCH-02` | Episode tracking for series/anime: total episodes, watched episodes, remaining episodes (derived), progress %, seasons, flexible custom properties | Phase 7 | `[x]` | Incrementing watched episodes to total automatically moves item cleanly to Watchlist Archive (verified in DB & widget tests) |
| `WCH-03` | Pinnable to navigation/favorites; completed items move to Watchlist Archive | Phase 7 | `[x]` | Archive/restore + navigation pin toggle verified |

#### I. Deep Voice Practice

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `DVP-01` | Long-term practice goals, daily recurring exercises generating fresh daily records, historical completed & incomplete sessions preserved | Phase 7 | `[x]` | Daily fresh reset & archive history retention verified across multi-day DB test |
| `DVP-02` | Adding a new recurring exercise updates daily progress bar from that day onward without distorting past history | Phase 7 | `[x]` | `effective_from_date` strictly preserves prior day totals & completion % (verified in `advanced_modules_test.dart`) |
| `DVP-03` | Task-level, daily, weekly, monthly, yearly progress bars; optional local audio recordings, practice notes, linked normal tasks | Phase 7 | `[x]` | `VoiceStatsCalculator` per-exercise/daily/weekly/monthly/yearly bars + `AttachmentService` storage ready |
| `DVP-04` | Explicitly separates practice completion metrics from measurable vocal improvement logs (e.g., baseline pitch/resonance/clarity scores) | Phase 7 | `[x]` | Dedicated `voice_measurements` log & UI tab strictly separate from `voice_session_items` |

#### J. Custom No-Code Section Builder (Day-One Requirement)

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `CSB-01` | Create/edit/archive/restore/favorite/pin custom sections without code | Phase 4 / 7 | `[x]` | Live `CustomSectionsScreen` + `CustomSectionRepository` verified in DB & widget tests |
| `CSB-02` | Field types: Text, Long text, Number, Date, Checkbox, Select, Multi-select, URL, Files, Images, Relationships | Phase 7 | `[x]` | All 11 typed `CustomFieldType` definitions live & verified |
| `CSB-03` | Views: List, Gallery, Table, Calendar, Board (grouped by Select field) | Phase 7 | `[x]` | All 5 `CustomViewType` renderers live & tested (`advanced_flow_widget_test.dart`) |
| `CSB-04` | Full integration with Global Search, Tags, Universal Relationships, Quick Notes, Templates, Archive, Trash, and Encrypted Backup/Sync | Phase 7–8 | `[x]` | Offline FTS5 indexing, Quick Note routing, Universal Templates, and `.lifeos-backup` restore all verified |

---

### 2.3 Global System Features (Section 6)

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `GLB-01` | **Global Search:** Offline FTS5 search across all built-in + custom sections (title, content, custom fields) with section, date, category, and archive filters | Phase 4 / 7 | `[x]` | SQLite FTS5 `search_index` + `GlobalSearchService` + UI live and verified across built-in & custom records |
| `GLB-02` | **Archive:** Module-level archive separate from Trash; archived records remain searchable and restorable | Phase 4–7 | `[x]` | `archived_at` strictly separate from `deleted_at` with live Archive views across Goals, Habits, Notes, Content Library, Prompts, and Watchlist |
| `GLB-03` | **Trash:** Soft-delete retention for 6 months (180 days), restore, manual permanent delete with confirmation, automatic purge after 6 months | Phase 4 | `[x]` | `TrashService` + `TrashScreen` + startup auto-purge verified in `core_services_test.dart` & widget integration test |
| `GLB-04` | **Tags:** Global & section-scoped tags; multi-tag per record; filter, search, rename, merge, delete | Phase 4 | `[x]` | `TagsService` + `TagsManagerScreen` verified (including atomic duplicate-safe merge) |
| `GLB-05` | **Activity History:** Logs significant mutations (create, edit, delete, complete, reopen, goal update, archive, restore, custom schema change, backup, restore); filterable by date/module/action | Phase 4 | `[x]` | `ActivityLogService` + `ActivityHistoryScreen` verified in DB tests |
| `GLB-06` | **Notification Center:** 100% offline; task/goal/habit/custom/daily-planning/end-of-day reminders; read/unread, snooze, quiet hours, per-module preferences; Android & Windows native notifications | Phase 4 / 7 | `[x]` | Offline `NotificationCenterService` + `NotificationCenterScreen` + overnight Quiet Hours, snooze, & Automation notification action verified |
| `GLB-07` | **Universal Relationships:** Cross-module 1:1, 1:N, M:N links preserved across backup, restore, and sync | Phase 4 / 7 | `[x]` | `EntityLinkService` + live Relationships viewer in `AnalyticsScreen` + encrypted backup/restore verified |
| `GLB-08` | **No-Code Automation Builder:** Trigger → Conditions → Actions; offline execution; enable/disable; run history; error handling; loop prevention (`max_depth` + execution context tracking) | Phase 7 | `[x]` | `AutomationRepository` + `AutomationsScreen` with depth-3 loop prevention & 5-error circuit breaker verified in `advanced_modules_test.dart` |
| `GLB-09` | **Universal Template Library:** Create, save-from-record, reuse, duplicate, edit, archive templates across built-in & custom sections (copies, not live links) | Phase 7 | `[x]` | `TemplateRepository` + `TemplatesScreen` copy-on-apply instantiation verified in DB tests |

---

### 2.4 Backup, Multi-Device Sync & Security (Sections 7–8)

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `BKP-01` | Google Drive visible folder structure: `Life OS/{Backups,Sync,Attachments}/` | Phase 8 | `[x]` | `GoogleDriveRestTransport` (`drive.file` scope, zero hardcoded OAuth secrets) + `InMemoryDriveTransport` folder hierarchy verified |
| `BKP-02` | Daily automatic backup (Android WorkManager + Windows scheduler/catch-up), manual backup, pre-migration & pre-restore local safety backups, version inspection | Phase 8 | `[x]` | Verified pre-migration `VACUUM INTO`, automatic pre-restore safety snapshot, manual dual-password encrypted backups, and `BackupHistories` ledger live |
| `BKP-03` | Incremental synchronization: device IDs, local change journal (`sync_journal`), incremental encrypted delta uploads/downloads, version tracking, retry queue, manual Sync Now | Phase 8 | `[x]` | `IncrementalSyncService` encrypted `.lifeos-delta` upload/download & peer watermark tracking verified across 2 simulated devices |
| `BKP-04` | Non-destructive conflict detection & user-understandable resolution UI (`sync_conflicts`) | Phase 8 | `[x]` | Concurrent multi-device edits preserved in `sync_conflicts` with `Keep Local` / `Keep Remote` UI in `BackupSyncScreen` |
| `BKP-05` | Manual import/export: versioned encrypted full backup (`.lifeos-backup`), readable JSON export, per-section CSV export; includes all records, attachments, custom sections, relations, templates, layout, settings, automations | Phase 8 | `[x]` | `BackupExportService` full encrypted backup + attachments, readable JSON, CSV, and corrupt-archive abort verified in `backup_security_sync_test.dart` |
| `SEC-01` | Authenticated encryption: **AES-256-GCM** + **Argon2id** KDF + CSPRNG random 256-bit DEK + versioned header + encrypted attachments + SHA-256/GCM integrity checks | Phase 8 | `[x]` | `BackupCryptoEngine` verified for ciphertext authenticity, AAD binding, SHA-256 verification, and tamper rejection |
| `SEC-02` | **Two independent backup passwords** wrapping the same random DEK (Key Slot A + Key Slot B); either unlocks backup; plaintext passwords never stored; UI explicitly warns protection equals the weaker credential | Phase 8 | `[x]` | Automated tests prove Slot A alone & Slot B alone unlock identical DEK, wrong password fails, rotating Slot A leaves Slot B intact, and UI displays weaker-credential warning |
| `SEC-03` | Optional App Lock (separate from backup encryption): PIN/password, OS biometrics (`local_auth`), auto-lock inactivity timer | Phase 8 | `[x]` | `AppLockService` (salted Argon2id verifier, zero plaintext stored) + `AppLockGate` Liquid Glass overlay verified |

---

### 2.5 Design System & UX (Sections 10–11)

| ID | Requirement | Phase | Status | Verification Criteria |
|---|---|---|---|---|
| `DES-01` | Light tokens (`#F2F2F7`, `#FFFFFF`, `#E5E5EA`, `#1C1C1E`, `#636366`, `#007AFF`) & Dark tokens (`#090B10`, `#191D27`, `#242A37`, `#F5F5F7`, `#AEB4C0`, `#0A84FF`) with identical geometry | Phase 3 | `[x]` | Verified in `test/unit/design_system_test.dart` + interactive Light/Dark preview |
| `DES-02` | 4dp spacing grid & exact geometry tokens (20dp margin, 24dp section gap, 16dp card padding, 22/16/12/32dp radii, 50dp button, 44×44dp min touch target, 56dp FAB, 68dp+safe bottom bar) | Phase 3 | `[x]` | Enforced via `LifeOsSpacing` & `LifeOsRadii` + unit tests passing |
| `DES-03` | Bundled offline **Inter Variable** typography scale (34/22/17/16/14/12 sp) with accessibility text scaling | Phase 3 | `[x]` | Bundled `assets/fonts/Inter-Variable.ttf`; verified 2.0x text scaling with zero overflow |
| `DES-04` | Single consistent monochrome rounded icon family (`lucide_icons_flutter`, 24dp, ~1.75–2dp stroke, accent on active states) | Phase 3 | `[x]` | Exclusively using `lucide_icons_flutter 4.0.5` |
| `DES-05` | Restrained Liquid Glass (`BackdropFilter` 20–28dp nav / 16–22dp controls, adaptive tint, ~1dp specular border, subtle shadow) reserved for nav/toolbars/FAB/popovers/controls; quieter standard cards for content | Phase 3 | `[x]` | `LiquidGlassSurface` + `LifeOsCard` + verified Reduce Transparency fallback |
| `DES-06` | Motion tokens (120–160ms press feedback, 200–280ms transitions, spring physics, `MediaQuery.disableAnimations` reduced-motion support) | Phase 3 | `[x]` | `LifeOsMotion` + `LifeOsPressable` honoring reduced-motion |
| `DES-07` | Theme modes: Light, Dark, System Automatic | Phase 3–4 | `[x]` | Persisted to SQLite `app_settings` & verified across close/reopen restart test |
| `DES-08` | Build screens strictly in Section 11 order (1. App shell → 18. Backup/Sync) | Phase 4–8 | `[x]` | All 18 screens across Shell, Productivity, Creator, Personal, Custom Builder, Templates, Automations, Analytics, Settings, and Backup/Sync implemented & verified |
