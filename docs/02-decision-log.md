# Life OS — Project Decision Log (ADRs)

> **Document Role:** Persistent Architecture Decision Record (ADR) log. Every significant technical choice, verified package version, rejected alternative, and security/engineering trade-off is recorded here.
>
> **Last Updated:** 2026-12-22

---

## ADR-001: Verified Flutter 3.50 & Dart 3.14 Toolchain + `material_ui` Adoption

- **Status:** Accepted
- **Context:** Inspected local toolchain (`Flutter 3.50.0`, `Dart 3.14.0`, Android SDK 34/35/36, build-tools `35.0.0`, JDK 21). In Flutter 3.50.0, `package:flutter/material.dart` is `@Deprecated` (deprecated since v3.47.0-0.0.pre) in favor of standalone `package:material_ui/material_ui.dart` (`material_ui: ^1.0.0`).
- **Decision:** Target Flutter `>=3.50.0` / Dart `^3.14.0` and import `package:material_ui/material_ui.dart` alongside `package:flutter/widgets.dart` so the codebase follows Rule 5 (zero deprecated APIs).
- **Consequences:** Clean analyzer output on Flutter 3.50+, full compatibility with `flutter_riverpod 3.5.0` (which depends on `material_ui: ^1.0.0`).

---

## ADR-002: SQLite Access via Drift 2.36 + `drift_flutter` 0.3.1 + Native Assets (`sqlite3` 3.9.3)

- **Status:** Accepted
- **Context:** `sqlite3_flutter_libs` is officially End-of-Life (`0.6.0+eol`, Feb 2026). Drift `2.36.0` + `drift_flutter 0.3.1` + `sqlite3 3.9.3` now bundle SQLite natively across Android, Windows, Linux, macOS, and iOS via Dart Build Hooks (Native Assets), with `SQLITE_ENABLE_FTS5` and `SQLITE_ENABLE_JSON1` compiled in.
- **Decision:**
  - Use `drift: ^2.36.0`, `drift_flutter: ^0.3.1`, `drift_dev: ^2.36.0`, `path_provider: ^2.1.7`. Do NOT add `sqlite3_flutter_libs`.
  - Store database in `getApplicationSupportDirectory()` (Android internal app files; Windows `%APPDATA%\LifeOS\`), with `PRAGMA foreign_keys = ON;`, `PRAGMA journal_mode = WAL;`, and `PRAGMA busy_timeout = 5000;`.
  - Use Drift schema exports (`drift_dev schema dump` + `schema steps`) so every schema migration from v1 onward is covered by automated migration tests.
- **Consequences:** Native FTS5 full-text search, zero manual C library packaging on Android/Windows, fast unit tests via `NativeDatabase.memory()`.

---

## ADR-003: State Management with Riverpod 3.5.0 & Code Generation (`riverpod_annotation` 4.0.8)

- **Status:** Accepted
- **Context:** Riverpod 3.x moved `StateProvider`, `StateNotifierProvider`, and `ChangeNotifierProvider` to legacy imports, unified `Ref`, introduced `ref.mounted` checks after async gaps, added default auto-retry (10 attempts), and pauses out-of-view providers automatically.
- **Decision:**
  - Use `flutter_riverpod: ^3.5.0`, `riverpod_annotation: ^4.0.8`, `riverpod_generator: ^4.0.10`.
  - Use `Notifier`, `AsyncNotifier`, and `StreamNotifier` (via `@riverpod`) exclusively — zero legacy providers.
  - Configure a custom retry policy on root `ProviderScope` so local SQLite/validation errors surface immediately instead of retrying 10 times silently.
  - Guard all async notifier mutations with `if (!ref.mounted) return;`, and mark long-lived services (DB, sync coordinator, notification scheduler, focus timer) with `keepAlive: true`.
- **Consequences:** Modern, type-safe reactive streams directly from Drift queries with strict lifecycle safety.

---

## ADR-004: Hybrid Database Modeling (Specialized Relational Tables + Custom Section Engine)

- **Status:** Accepted
- **Context:** Forcing Tasks, Habits, Goals, Content Studio, Watchlist, and Deep Voice into a generic EAV schema degrades query performance, type safety, and analytics correctness. Conversely, deferring the Custom No-Code Section Builder risks painful rewrites later.
- **Decision:**
  - Model all 9 built-in modules with strongly typed relational SQLite tables, foreign keys, and indexes.
  - Include the Custom No-Code Section Builder tables (`custom_sections`, `custom_fields`, `custom_records`, `custom_views`) in **schema v1** from day one, storing structured field definitions relationally and record values as validated typed JSON (`json1` + indexed materialized search tokens in `search_index` FTS5).
  - Connect built-in and custom entities uniformly through shared services (`entity_tags`, `entity_links`, `attachments`, `search_index`, `activity_logs`, `sync_journal`) using stable `(entity_type, entity_id)` UUIDv7/UUIDv4 keys.
- **Consequences:** Fast, exact SQL analytics for tasks/habits/goals/voice AND first-class custom sections that participate seamlessly in search, relationships, tags, templates, automations, and encrypted sync.

---

## ADR-005: Hybrid Native Cryptography (`sodium_libs` Argon2id + `cryptography_plus` AES-256-GCM)

- **Status:** Accepted
- **Context:** Section 8 mandates **AES-256-GCM** + **Argon2id** across Android and Windows. Pure-Dart Argon2id at OWASP parameters (64 MiB RAM, 3 iterations) is unacceptably slow on mid-range Android CPUs (blocking or taking 10–20+ seconds), while libsodium's native AES-256-GCM requires CPU AES-NI hardware and fails on some ARM Android devices without crypto extensions.
- **Decision:**
  - Abstract cryptography behind a clean `VaultCryptoEngine` interface.
  - Use **`sodium_libs: ^4.0.1`** (native C libsodium binaries on Android & Windows) for **Argon2id** key derivation (`crypto.pwhash` with explicit `memLimit = 64 MiB`, `opsLimit = 3`, salt = 16 bytes — stored in header for future tuning), CSPRNG (`randombytes`), and secure key zeroization (`SecureKey.dispose()`).
  - Use **`cryptography_plus: ^3.0.0`** + **`cryptography_flutter_plus: ^3.2.0`** for **AES-256-GCM** (hardware-accelerated via Android JCA/BoringSSL and portable AOT Dart on Windows), always running heavy encrypt/decrypt/KDF operations in a background `Isolate` so UI never drops frames.
  - Store Argon2id parameters (`alg`, `v`, `m`, `t`, `p`) inside every encrypted envelope header so future devices can re-wrap keys with stronger parameters without breaking old backups.
- **Consequences:** Fast (<400ms) OWASP-compliant Argon2id on both Android & Windows, portable universal AES-256-GCM, and zero UI jank.

---

## ADR-006: Two Independent Backup Passwords via Dual Key-Encryption-Key (KEK) Slots

- **Status:** Accepted (with explicit security trade-off disclosure)
- **Context:** User requires two independent backup passwords where either password can unlock the same backup.
- **Decision:**
  - Generate one 256-bit random Data Encryption Key (**DEK**) via CSPRNG per vault epoch.
  - Encrypt backup payload & sync deltas using **AES-256-GCM** with DEK (unique random 96-bit nonce per artifact + AAD binding format version, vault ID, and artifact type).
  - Derive `KEK_A = Argon2id(Password_A, Salt_A, params)` and wrap DEK → `Slot_A = AES-256-GCM(KEK_A, Nonce_A, DEK, AAD="slot_a")`.
  - Derive `KEK_B = Argon2id(Password_B, Salt_B, params)` and wrap DEK → `Slot_B = AES-256-GCM(KEK_B, Nonce_B, DEK, AAD="slot_b")`.
  - Never persist Password A or Password B in plaintext anywhere. On unlock, attempt unwrapping Slot A then Slot B; whichever authenticates recovers the exact DEK. Changing Password A only re-wraps Slot A without re-encrypting the vault (rotating the DEK is also supported as an explicit "Rekey Vault" operation).
- **Trade-off Explicitly Disclosed:** Because either password independently recovers the DEK, effective security is bounded by `min(strength(Password_A), strength(Password_B))`. The UI will enforce strong minimum length/entropy guidance and clearly explain this trade-off when configuring both passwords.

---

## ADR-007: Google Drive Storage (`drive.file` Scope) & Dual-Platform OAuth Strategy

- **Status:** Accepted
- **Context:**
  1. `google_sign_in 7.2.0` officially supports Android/iOS/macOS/Web, **not Windows desktop**.
  2. Requesting broad `https://www.googleapis.com/auth/drive` scope on a public app triggers Google's expensive annual CASA Tier 2 security verification.
  3. The repository is **public on GitHub**, so no OAuth `client_secret` may ever be committed.
- **Decision:**
  - Use least-privilege scope **`https://www.googleapis.com/auth/drive.file`**, which creates and manages the visible `Life OS/{Backups,Sync,Attachments}/` folders in the user's Google Drive without accessing unrelated Drive files or requiring restricted-scope audits.
  - Abstract auth behind `CloudAuthService`:
    - **Android:** `google_sign_in: ^7.2.0` (native Android OAuth client bound by package ID + release SHA-1; no secret needed).
    - **Windows:** OAuth 2.0 loopback flow (`http://127.0.0.1:<ephemeral-port>` with PKCE via `googleapis_auth` + `url_launcher`), storing refresh tokens in Windows Credential Manager via `flutter_secure_storage: ^11.2.0`.
  - **Public Repo Credential Hygiene:** Inject OAuth client IDs (and Windows desktop OAuth config) at GitHub Actions release build time via `--dart-define` from encrypted GitHub Secrets, AND provide an optional "Bring Your Own Google OAuth Client ID" setting for self-builders.
- **Consequences:** Full Android + Windows Drive support, zero committed secrets, visible `Life OS/` folder, minimal Drive permissions.

---

## ADR-008: Incremental Sync Protocol (Change Journal + Hybrid Logical Clocks + Non-Destructive Conflicts)

- **Status:** Accepted
- **Context:** Uploading the full SQLite DB on every small change wastes bandwidth and causes overwrite races between Android and Windows.
- **Decision:**
  - Every device generates a persistent UUID (`device_id`) and monotonic change counter (`seq`).
  - Every local domain write atomically appends an entry to `sync_journal` (table, entity UUID, operation `upsert`/`soft_delete`/`purge`, field-level JSON payload, `base_version`, `hlc_timestamp`, `device_id`).
  - Sync uploads compact encrypted delta batches (`Life OS/Sync/deltas/<device_id>_<from_seq>_<to_seq>.lifeos-delta`) plus a lightweight encrypted per-device manifest (`Life OS/Sync/devices/<device_id>.manifest.json`). Per-device files eliminate concurrent-write races on Google Drive!
  - On download, remote deltas are applied idempotently in HLC order. If a local entity has unsynced edits (`local_dirty = true`) whose `base_version` diverges from an incoming remote edit on overlapping fields, **neither version is discarded**: both payloads are recorded in `sync_conflicts` and surfaced in the Conflict Resolution UI (Keep Local / Keep Remote / Keep Both as Copy / Field Merge).
  - Attachments are content-addressed (`sha256`), encrypted once with the DEK, and deduplicated under `Life OS/Attachments/<sha256>.enc`.
- **Consequences:** Fast tiny delta uploads, zero blind last-write-wins data destruction, works cleanly over Drive's file-based API without any backend server.

---

## ADR-009: Cross-Platform Background Scheduling & Offline Notifications

- **Status:** Accepted
- **Context:** Android and Windows have fundamentally different background execution models; OS battery optimization (Android Doze/OEM task killers) can delay background jobs.
- **Decision:**
  - **Notifications:** Use `flutter_local_notifications: ^23.2.0` (officially supports BOTH Android notifications and Windows native Toast notifications via `flutter_local_notifications_windows`) + an in-app `notifications` SQLite table for the Notification Center, read/unread state, snooze, and quiet-hours filtering.
  - **Android Background Sync/Backup/Purge:** `workmanager: ^0.10.10` scheduling periodic daily backup (requiring network & not-low-battery constraints) and 6-month Trash auto-purge.
  - **Windows Background Sync/Backup/Purge:** Register an optional user-level Windows Task Scheduler task (no admin privileges required, via `schtasks /Create /SC DAILY ...` invoking `life_os.exe --background-task=daily-backup`) PLUS an automatic startup/resume catch-up scheduler whenever the app opens or resumes.
- **Consequences:** Reliable daily backups and Trash cleanup without pretending Android Doze or closed desktop apps guarantee exact-second execution.

---

## ADR-010: Design System — Offline Inter Variable Font, Lucide Icons & Liquid Glass Performance Budget

- **Status:** Accepted
- **Context:** Section 10 specifies Inter Variable, a single rounded 24dp / 1.75–2dp stroke monochrome icon pack, and Apple-inspired Liquid Glass without frame drops on mid-range Android devices.
- **Decision:**
  - **Typography:** Bundle **Inter Variable** (OFL-1.1 licensed) directly in `assets/fonts/` instead of runtime `google_fonts` HTTP fetching — guarantees 100% offline first-launch rendering and zero font flash.
  - **Icons:** Standardize exclusively on **`lucide_icons_flutter: ^4.0.5`** (ISC licensed, uniform rounded stroke, 24dp default, clean monochrome + accent active state).
  - **Liquid Glass Discipline:** Build a dedicated `LiquidGlassSurface` primitive with configurable `sigma` (20–28dp for nav/overlays, 16–22dp for compact controls), adaptive light/dark tint, subtle 1dp specular hairline border, soft shadow, and an automatic **"Reduce Transparency / Performance Mode"** toggle (also honoring OS `MediaQuery.highContrast` / reduced motion). Never nest `BackdropFilter` layers; use opaque/quietly elevated adaptive surfaces for scrollable content cards.
- **Consequences:** Crisp 60/120fps scrolling on Android & Windows while preserving authentic iOS-inspired Liquid Glass visual hierarchy.

---

## ADR-011: Navigation Architecture (GoRouter 18 + Adaptive Platform Shell)

- **Status:** Accepted
- **Context:** Section 11 forbids stretching mobile layouts onto desktop monitors and requires pinned favorite modules (including custom sections) to appear seamlessly in navigation.
- **Decision:**
  - Use **`go_router: ^18.2.1`** with typed routes and a stateful `ShellRoute` preserving per-section scroll & filter state.
  - **Mobile (`< 720dp`, Android phones):** Floating Liquid Glass bottom navigation capsule (`68dp + safe area`, `32dp` radius) with Dashboard, Today, Studio, Notes, and Modules drawer/sheet + `56dp` Liquid Glass Quick Action / Quick Note FAB.
  - **Tablet / Desktop (`>= 720dp`, Windows & tablets):** Collapsible floating Liquid Glass navigation rail/sidebar (`260dp` expanded / `76dp` collapsed) with Pinned Favorites, Core Modules, Creator Modules, Custom Sections, Archive/Trash, Settings, plus global keyboard shortcuts (`Ctrl+K` Global Search, `Ctrl+N` Quick Note, `Ctrl+T` New Task).
- **Consequences:** Native ergonomics on both touch phones and mouse/keyboard desktops from a single responsive shell.

---

## ADR-012: Multi-Platform CI/CD & Release Distribution via GitHub Actions

- **Status:** Accepted
- **Context:** Current development VM is Ubuntu 24.04 Linux x64, which can compile Android APKs locally (`flutter build apk`) and run full Dart/Flutter unit & widget tests, but cannot natively link Windows MSVC `.exe`/MSIX binaries.
- **Decision:**
  - Configure GitHub Actions workflows:
    - `ci.yml` (on PR/push): `dart format --output=none --set-exit-if-changed`, `flutter analyze`, `flutter test`, Drift migration tests, Android debug build check (`ubuntu-latest`), Windows build check (`windows-latest`).
    - `release.yml` (on `v*.*.*` tags): Builds signed Android APK (universal + split-per-abi) on `ubuntu-latest` and Windows portable ZIP + Inno Setup / MSIX installer on `windows-latest`, attaching SHA-256 checksums and changelog notes to GitHub Releases.
- **Consequences:** Automated, reproducible dual-platform builds from a single public GitHub repository.

---

## ADR-013: Finalized Drift v1 Schema, Pre-Migration `VACUUM INTO` Safety Backups & Shared Offline Services

- **Status:** Accepted (Implemented in Phase 4)
- **Context:** Phase 4 locks the full relational + day-one Custom Section Builder + shared services SQLite schema before implementing any Phase 5–7 productivity modules, guaranteeing zero destructive upgrades and full restart persistence from day one.
- **Decision:**
  - Exported the canonical Drift v1 schema snapshot to `drift_schemas/drift_schema_v1.json` and generated automated migration verification helpers in `test/database/generated_migrations/`.
  - Configured `AppDatabase` with `PRAGMA foreign_keys = ON`, `PRAGMA journal_mode = WAL`, and `PRAGMA busy_timeout = 5000`.
  - Enforced automatic pre-migration local safety snapshots via SQLite `VACUUM INTO` (safe under live WAL mode), verified with `PRAGMA integrity_check` and SHA-256 checksums, recorded in `backup_histories` prior to running transactional non-destructive `onUpgrade` steps followed by `PRAGMA foreign_key_check`.
  - Wired SQLite FTS5 `search_index` (`unicode61 remove_diacritics 2`), global & module-scoped `TagsService` (including atomic duplicate-safe tag merges), `EntityLinkService` (`1:1`, `1:N`, `M:N` cardinality checks), 6-month (180-day) `TrashService` strictly separate from `archived_at` Archives, `ActivityLogService`, offline `NotificationCenterService` (with overnight quiet-hours deferral), persistent `SettingsService`, and append-only `SyncJournalService` with HLC clocks.
- **Consequences:** Every future Phase 5–8 feature builds on a verified, restart-safe, migration-tested offline SQLite foundation without schema rewrites.

