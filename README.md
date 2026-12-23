# Life OS

**Life OS** is an offline-first, modular, extensible personal operating system built with **Flutter**, **Dart**, **SQLite (Drift)**, and **Riverpod**, targeting **Android** and **Windows desktop**.

Designed around a multi-channel YouTube creator workflow and full-life personal management, Life OS pairs specialized relational modules with a day-one Custom No-Code Section Builder, an Apple-inspired iOS Liquid Glass design language, and client-side AES-256-GCM + Argon2id encrypted Google Drive backup and incremental sync.

## Project Status

| Phase | Scope | Status |
|---|---|---|
| **Phase 1** | Product Discovery & Technical Validation | Complete |
| **Phase 2** | System Architecture, Schema, Sync & Security Design | Complete |
| **Phase 3** | Design System (Liquid Glass Light/Dark, Tokens, Components) | Complete (Verified) |
| **Phase 4** | Core Application Foundation (App Shell, Drift v1, Settings, Search) | Complete (Verified) |
| **Phase 5** | Core Productivity Modules (Dashboard, Tasks, Goals, Habits, Notes) | Complete (Verified) |
| **Phase 6** | Creator Modules (Channels, Titles, Scripts, Content Library, Prompts) | Complete (Verified) |
| **Phase 7** | Advanced Modules (Watchlist, Deep Voice, Custom Sections, Relations, Templates, Automations, Analytics) | Complete (Verified) |
| **Phase 8** | Encryption, Two-Password Backup, Google Drive & Incremental Sync, App Lock | Complete (Verified) |
| **Phase 9** | QA, Offline/Migration/Sync/Security/Performance Testing | Complete (Verified) |
| **Phase 10** | Release Engineering (Android APK + Windows Installer via GitHub Releases) | Complete (Verified) |

## Documentation

- [01 — PRD, Feature Spec & Requirements Coverage Checklist](docs/01-prd-and-requirements-checklist.md)
- [02 — Project Decision Log (ADRs)](docs/02-decision-log.md)
- [03 — Technical Risk & Blocker Register](docs/03-risk-register.md)
- [04 — System Architecture, DB Schema, Sync Protocol & Threat Model](docs/04-architecture.md)
- [05 — Design System Specification & Responsive Rules](docs/05-design-system-spec.md)
- [06 — Database & Migration Engineering Guide](docs/06-database-and-migration-guide.md)
- [07 — User Guide & Disaster Recovery Playbook](docs/07-user-and-disaster-recovery-guide.md)
- [08 — QA, Security & Performance Audit Report](docs/08-qa-and-security-audit-report.md)

## Security & Public Repository Policy

- **Zero personal data** or local databases are stored in this repository.
- **Zero private credentials** or OAuth secrets are committed; release OAuth configuration is injected at build time via `--dart-define` (or user-provided in Settings for self-builds).
- **Zero mandatory cloud servers**; all core features operate 100% offline with local SQLite as the source of truth.
