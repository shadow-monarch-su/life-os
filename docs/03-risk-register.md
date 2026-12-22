# Life OS — Technical Risk & Blocker Register

> **Document Role:** Honest engineering assessment of real technical risks, platform constraints, missing inputs, and mitigations. Updated continuously throughout all 10 phases.
>
> **Last Updated:** 2026-12-22

---

## Active Blockers & Pre-Build Clarifications

| ID | Severity | Item | Reality / Engineering Impact | Proposed Resolution / Mitigation |
|---|---|---|---|---|
| `BLK-01` | **Resolved** | **Approved Visual Reference Images Received** | All 4 user-approved Liquid Glass mockups (Light/Dark Dashboard, Tasks, Content Studio, Design System Spec Sheet) were received and mapped into Phase 3 Design System tokens & components. | Personal reference screenshots are intentionally NOT committed to public GitHub (Section 9 privacy); all visual geometry, color tokens, blur tiers, and mountain horizon atmospheres are captured cleanly in `docs/05-design-system-spec.md` and `lib/core/design_system/`. |
| `BLK-02` | **Medium (Release-time)** | **Windows Native Compilation on Linux VM** | This dev VM runs Ubuntu 24.04 Linux x64. Android APKs and all Dart/Drift/Widget tests compile and execute locally, but Windows MSVC `.exe` binaries cannot be cross-compiled on Linux. | Configure GitHub Actions (`windows-latest`) in Phase 4/10 to verify Windows compilation on every commit and produce Windows installers on release tags. Validate desktop 1280×800 / 1440×900 responsive layouts locally via Flutter widget/golden tests (and optional Linux desktop target after installing `libgtk-3-dev`). |
| `BLK-03` | **Medium (Phase 8)** | **Google Cloud OAuth Client Setup for Public Repo** | Google Drive sync requires an OAuth Client ID (Android + Windows Desktop). Public GitHub repos cannot commit `client_secret` strings, and Google restricts unverified OAuth consent screens to 100 test users (more than sufficient for personal use!). | Build OAuth client configuration as runtime/build-time injection (`--dart-define` from GitHub Secrets + optional user-entered Client ID in Settings). Use least-privilege `drive.file` scope so no paid CASA security audit is required. User creates a free personal Google Cloud OAuth Client once in Phase 8 (we will provide exact step-by-step setup docs). |

---

## Technical Risks & Mitigations

| ID | Area | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|---|
| `RSK-01` | **Security / UX** | **Two-Password Weakest-Link Trade-off** | High (by design) | High | Because either Password A or Password B unlocks the DEK, an attacker only needs to crack the weaker password. Mitigate by enforcing >=12-char minimum (or passphrase meter), Argon2id 64 MiB / 3 ops, zero plaintext storage, and explicit UI disclosure during setup. |
| `RSK-02` | **Security / Perf** | **Argon2id Memory & Latency on Low-End Android** | Medium | Medium | 64 MiB Argon2id runs in ~150–400ms via native C `sodium_libs` in a background Isolate. Store KDF params (`m`, `t`, `p`) per key slot so future upgrades never break existing backups; guard against OOM on constrained devices with an explicit fallback/warning threshold. |
| `RSK-03` | **Sync / Data Safety** | **Google Drive File Races & Partial Uploads** | Medium | High | Avoid single-file DB overwrite completely. Use append-only per-device delta files (`<device_id>_<seq>.lifeos-delta`), checksum verification, atomic download-verify-apply transactions, and `sync_conflicts` table so concurrent edits never silently overwrite each other. |
| `RSK-04` | **Sync / Schema** | **Custom Section Schema Divergence Across Devices** | Medium | High | If Device A renames/adds a custom field while Device B edits a record offline, naive positional columns break. Mitigate by keying custom field values in JSON by immutable `field_id` UUID (never by display name) and versioning custom section schema updates in `sync_journal`. |
| `RSK-05` | **Rendering / Perf** | **Liquid Glass `BackdropFilter` GPU Cost on Android** | Medium | Medium | Stacked or scrolling `BackdropFilter` widgets cause severe frame drops on mid-range Android GPUs. Strictly obey Section 10H: apply `BackdropFilter` ONLY on floating nav, toolbars, FABs, and popovers; use non-blurred adaptive surfaces on scrolling cards; provide a "Reduce Transparency" performance setting. |
| `RSK-06` | **Tasks / Timezones** | **Midnight Rollover, Clock Skew & DST Edge Cases** | Medium | High | Storing daily task/habit/voice instances as raw UTC timestamps causes midnight shifts across timezones. Store calendar day keys as ISO local date strings (`YYYY-MM-DD`, e.g., `2026-12-22`) for daily logs/streaks/instances, while storing audit & sync ordering timestamps in UTC ISO-8601 + HLC. |
| `RSK-07` | **Automations** | **Infinite Automation Loops** | Low | High | An automation updating an entity that re-triggers itself or a partner rule could freeze the app. Mitigate with an `AutomationExecutionContext` carrying `visitedRuleIds` + hard `maxDepth = 5`, plus circuit-breaker auto-disable after 3 consecutive errors with user-visible error log. |
| `RSK-08` | **OS Background** | **Android Doze / OEM Battery Killers & Closed Windows App** | High | Medium | Android OEMs (Xiaomi/Samsung/OnePlus) aggressively defer WorkManager; Windows stops background timers when logged off. Never promise exact-minute cloud backups: pair OS schedulers with automatic foreground/launch catch-up checks ("last backup >24h ago → run safely on Wi-Fi/network available") and clear sync/backup health badges. |
| `RSK-09` | **Ecosystem** | **Flutter 3.50 `material_ui` & Package Transitive Conflicts** | Low | Medium | Flutter 3.50 split `material_ui` into a standalone package and moved SQLite to Native Assets (`sqlite3` 3.x). Verified exact compatible versions (`drift 2.36.0`, `drift_flutter 0.3.1`, `flutter_riverpod 3.5.0`, `go_router 18.2.1`, `sodium_libs 4.0.1`) before scaffolding; pin and validate via `flutter pub get` + `flutter analyze` on day one of Phase 4. |
| `RSK-10` | **Audio / Attachments** | **Large Unbounded Attachment & Voice Recording Growth** | Medium | Medium | Voice recordings and prompt PDFs can bloat full backups if stored inside SQLite BLOBs. Store binary attachments & audio outside SQLite under app data (`attachments/<sha256>`), deduplicated by SHA-256, referenced by metadata rows in SQLite, and uploaded incrementally to `Life OS/Attachments/` once per hash. |
