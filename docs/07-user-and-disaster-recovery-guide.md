# Life OS — User Guide & Disaster Recovery Playbook

> **Version:** 1.0.0  
> **Platforms:** Android (Mobile & Tablet) · Windows (Desktop x64)  
> **Architecture:** 100% Offline-First Local SQLite + Optional Client-Side Encrypted Google Drive Sync

---

## 1. Installation & First Launch

### Android
1. Download `life-os-android-arm64-universal.apk` and `SHA256SUMS.txt` from the GitHub Releases page.
2. Verify the SHA-256 checksum before installing.
3. Install the APK and open **Life OS**. No account, cloud sign-in, or internet connection is required to start.

### Windows Desktop
1. Download `life-os-windows-x64.zip` and `SHA256SUMS.txt` from GitHub Releases.
2. Verify the SHA-256 checksum, extract the folder to a permanent location (e.g., `C:\Users\<You>\Apps\LifeOS\`), and launch `life_os.exe`.
3. Keyboard shortcuts on Windows:
   - `Ctrl + K`: Global Offline Search (FTS5)
   - `Ctrl + N`: Global Quick Note (route directly into General Notes, Script, Title, Prompt, or Custom Section)
   - `Ctrl + ,`: Settings & Storage Health

---

## 2. Core Daily Workflow

1. **Dashboard (Command Center):** Tap **Customize Dashboard** (sliders icon) to toggle, reorder, resize (half/full width), or **Restore Default** layout.
2. **Today & Tasks:**
   - **Today starts empty** until you tap **Open Today**. Opening Today generates scheduled recurring tasks for today and carries forward unfinished manual one-time tasks (recording `task_postponements` history).
   - Missed recurring tasks **never** carry forward into tomorrow — they remain honestly logged in their original day's history.
   - The daily progress ring measures **recurring tasks only**; manual tasks are tracked separately so extra ad-hoc work never distorts recurring consistency.
3. **Goals & Habits:**
   - Goals support **Linked Tasks**, **Weighted Milestones**, **Numeric Targets** (ascending or descending), and **Manual Slider** progress.
   - Habits support flexible recurrence, streak-protected **Rest Days**, and duplicate-free updates from linked recurring tasks.
4. **Content Studio & Prompt Library:**
   - Add channels dynamically (**Channels** tab) — zero channels are hardcoded.
   - Mark a Script **Complete** and it automatically enters the **Active Content Library** until you tap **Mark Video Published**, which archives it cleanly into **Archive Content Library**.
   - Every edit to a Prompt saves an immutable version snapshot (`v1`, `v2`, ...) that can be restored non-destructively at any time.
5. **Watchlist, Deep Voice Practice & Custom Sections:**
   - Watchlist tracks episodes across built-in and custom categories and moves finished items to **Watchlist Archive** automatically.
   - Deep Voice Practice resets fresh daily while preserving historical sessions and separating practice streaks from measurable vocal metrics (e.g. Hz, resonance).
   - **Custom Sections** lets you build unlimited no-code databases with 11 typed fields and 5 views (`List`, `Gallery`, `Table`, `Calendar`, `Board`), all searchable offline via SQLite FTS5.

---

## 3. Two-Password Encrypted Backups & Google Drive Sync

### Encryption Architecture
- Every `.lifeos-backup` archive and `.lifeos-delta` sync packet is encrypted locally on your device using **AES-256-GCM** authenticated encryption with a fresh CSPRNG 256-bit **DEK** (Data Encryption Key).
- You may configure **one primary password (Slot A)** plus an **optional second independent recovery password (Slot B)** wrapping the exact same random DEK via **Argon2id**.
- **Important Security Notice:** Either password alone can unlock the archive. Overall protection equals the **weaker** of the two passwords — keep both passwords strong and store your recovery password offline (e.g., encrypted password manager or physical vault).
- Plaintext passwords are **never** written to disk, SQLite, logs, or Google Drive.

### Google Drive Folder Structure (Least-Privilege `drive.file` Scope)
When connected with your Google account (via runtime OAuth Client ID `--dart-define=LIFE_OS_GOOGLE_CLIENT_ID=...` or local settings — zero secrets are hardcoded in public GitHub):
```text
Google Drive/
└── Life OS/
    ├── Backups/       # Full encrypted .lifeos-backup archives
    ├── Sync/          # Incremental encrypted .lifeos-delta packets per device
    └── Attachments/   # Content-addressed encrypted attachments
```

### Multi-Device Conflict Preservation
If you edit the same record offline on both Android and Windows before syncing, Life OS **never** silently overwrites your work. Both payloads are preserved in **Settings → Backup, Sync & Security → Sync Conflicts** so you can choose **Keep Local** or **Keep Remote**.

---

## 4. Disaster Recovery & Safe Upgrade Playbook

### Restoring on a Brand-New Device
1. Install Life OS on the new Android or Windows device.
2. Open **Settings → Backup, Sync & Security**.
3. Select your `.lifeos-backup` archive (from local disk or downloaded from `Google Drive/Life OS/Backups/`) and unlock it with **either** Password A or Password B.
4. Life OS verifies AES-256-GCM authentication, SHA-256 checksum, and ZIP/JSON manifest integrity **before** modifying local SQLite.
   - If the file is corrupted or the password is wrong, restore aborts safely without touching any existing local data.
   - Before replacing local tables, Life OS writes an automatic **pre-restore safety backup** to local storage.

### Safe Schema Upgrades
- Before any future SQLite schema upgrade runs, `DatabaseBackupHelper` creates a verified `VACUUM INTO` safety copy (`PRAGMA integrity_check = ok` + SHA-256 recorded).
- Migrations are strictly non-destructive — no user records, custom sections, relationships, templates, or layouts are ever dropped.
- You can also trigger a manual **Local Safety Backup**, **Readable JSON Export**, or **CSV Export** anytime from **Settings** or **Backup, Sync & Security**.
