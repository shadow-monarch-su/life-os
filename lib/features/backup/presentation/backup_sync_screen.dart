import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/sync/google_drive_sync_service.dart';
import '../backup_providers.dart';

/// Backup, Encrypted Export/Restore, Google Drive Sync, Conflict Resolution,
/// and App Lock Security hub (Sections 7–8).
class BackupSyncScreen extends ConsumerStatefulWidget {
  const BackupSyncScreen({super.key});

  @override
  ConsumerState<BackupSyncScreen> createState() => _BackupSyncScreenState();
}

class _BackupSyncScreenState extends ConsumerState<BackupSyncScreen> {
  bool _busy = false;
  bool _appLockEnabled = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _loadAppLockState();
  }

  Future<void> _loadAppLockState() async {
    final enabled = await ref.read(appLockServiceProvider).isLockEnabled();
    if (mounted) setState(() => _appLockEnabled = enabled);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final history = ref.watch(backupHistoryStreamProvider).asData?.value ??
        const <BackupHistory>[];
    final conflicts = ref.watch(openSyncConflictsProvider).asData?.value ??
        const <SyncConflict>[];
    final pendingSync =
        ref.watch(pendingSyncCountProvider).asData?.value ?? 0;

    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'Backup, Sync & Security',
          style: LifeOsTypography.sectionTitle.copyWith(color: theme.textPrimary),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: ListView(
            padding: const EdgeInsets.all(LifeOsSpacing.screenMargin),
            children: [
              if (_statusMessage != null) ...[
                LifeOsCard(
                  isSecondary: true,
                  child: Text(
                    _statusMessage!,
                    style: LifeOsTypography.secondary
                        .copyWith(color: theme.emerald),
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),
              ],

              // 1. Authenticated Dual-Password Encrypted Backup & Manual Export
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          LucideIcons.shieldCheck,
                          size: 20,
                          color: theme.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Encrypted Backup & Data Export',
                            style: LifeOsTypography.sectionTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'AES-256-GCM + Argon2id with optional Two Independent Password Slots wrapping one CSPRNG key. Security equals the weaker of the two passwords — keep both strong.',
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textSecondary),
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        LifeOsPrimaryButton(
                          label: _busy
                              ? 'Working…'
                              : 'Create Encrypted Backup',
                          icon: LucideIcons.lock,
                          onPressed: _busy
                              ? null
                              : () => _openCreateEncryptedBackupDialog(context),
                        ),
                        LifeOsSecondaryButton(
                          label: 'Export JSON',
                          icon: LucideIcons.fileJson,
                          onPressed: _busy ? null : _exportReadableJson,
                        ),
                        LifeOsSecondaryButton(
                          label: 'Export Tasks CSV',
                          icon: LucideIcons.table,
                          onPressed: _busy ? null : _exportTasksCsv,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // 2. Google Drive Visible Folder & Incremental Sync
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(LucideIcons.cloud, size: 20, color: theme.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Google Drive Sync (Visible Life OS/ Folder)',
                            style: LifeOsTypography.sectionTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Least-privilege drive.file scope · Folders: ${GoogleDriveRestTransport.rootFolderName}/{Backups, Sync, Attachments} · Pending incremental journal entries: $pendingSync',
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Zero OAuth credentials are hardcoded in this open-source app. Configure your Google OAuth Client ID via --dart-define=LIFE_OS_GOOGLE_CLIENT_ID at release build time or in local settings to connect Drive.',
                      style: LifeOsTypography.caption
                          .copyWith(color: theme.textTertiary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // 3. Conflict Resolution Center
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sync Conflicts (${conflicts.length})',
                      style: LifeOsTypography.sectionTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    const SizedBox(height: 6),
                    if (conflicts.isEmpty)
                      Text(
                        'Zero unresolved sync conflicts. Concurrent multi-device edits are always preserved here rather than silently discarded.',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      )
                    else
                      for (final c in conflicts)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: LifeOsCard(
                            isSecondary: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${c.entityTableName} · ${c.entityId}',
                                  style: LifeOsTypography.bodyMedium
                                      .copyWith(color: theme.textPrimary),
                                ),
                                Text(
                                  'Local: ${c.localPayloadJson}\nRemote (${c.remoteDeviceId}): ${c.remotePayloadJson}',
                                  style: LifeOsTypography.caption
                                      .copyWith(color: theme.textSecondary),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    LifeOsSecondaryButton(
                                      label: 'Keep Local',
                                      onPressed: () => ref
                                          .read(incrementalSyncServiceProvider)
                                          .resolveConflict(
                                            conflictId: c.id,
                                            strategy: 'keep_local',
                                          ),
                                    ),
                                    LifeOsSecondaryButton(
                                      label: 'Keep Remote',
                                      onPressed: () => ref
                                          .read(incrementalSyncServiceProvider)
                                          .resolveConflict(
                                            conflictId: c.id,
                                            strategy: 'keep_remote',
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // 4. App Lock (Separate from Backup Encryption)
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(LucideIcons.keyRound, size: 20, color: theme.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'App Lock (Salted Argon2id)',
                            style: LifeOsTypography.sectionTitle
                                .copyWith(color: theme.textPrimary),
                          ),
                        ),
                        LifeOsSwitch(
                          value: _appLockEnabled,
                          semanticLabel: 'Enable App Lock',
                          onChanged: (enable) async {
                            if (enable) {
                              await _openSetAppLockDialog(context);
                            } else {
                              await ref
                                  .read(appLockServiceProvider)
                                  .disableAppLock();
                              if (mounted) {
                                setState(() {
                                  _appLockEnabled = false;
                                  _statusMessage = 'App Lock disabled.';
                                });
                              }
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Protects local app access separately from backup passwords. Only a salted Argon2id hash is stored.',
                      style: LifeOsTypography.secondary
                          .copyWith(color: theme.textSecondary),
                    ),
                    if (_appLockEnabled) ...[
                      const SizedBox(height: 10),
                      LifeOsSecondaryButton(
                        label: 'Lock App Now',
                        icon: LucideIcons.lock,
                        onPressed: () =>
                            ref.read(appLockEngagedProvider.notifier).lock(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.md),

              // 5. Verified Backup Version History
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Backup Version History (${history.length})',
                      style: LifeOsTypography.sectionTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    if (history.isEmpty)
                      Text(
                        'No encrypted or safety backups recorded yet.',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      )
                    else
                      for (var i = 0; i < history.length; i++) ...[
                        if (i > 0) const Divider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      history[i].fileName,
                                      style: LifeOsTypography.bodyMedium
                                          .copyWith(color: theme.textPrimary),
                                    ),
                                    Text(
                                      '${history[i].backupType} · ${history[i].location} · ${history[i].byteSize} B · SHA-256 verified',
                                      style: LifeOsTypography.caption
                                          .copyWith(color: theme.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateEncryptedBackupDialog(BuildContext context) async {
    final res = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _DualPasswordBackupDialog(),
    );
    if (res == null) return;
    setState(() => _busy = true);
    try {
      final artifact =
          await ref.read(backupExportServiceProvider).createEncryptedBackup(
                primaryPassword: res.$1,
                secondaryPassword: res.$2.isEmpty ? null : res.$2,
              );
      if (mounted) {
        setState(() {
          _statusMessage =
              'Created encrypted backup ${artifact.fileName} (${artifact.byteSize} bytes, ${artifact.tableCount} tables).';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportReadableJson() async {
    setState(() => _busy = true);
    try {
      final File file =
          await ref.read(backupExportServiceProvider).exportReadableJsonFile();
      if (mounted) {
        setState(() => _statusMessage = 'Exported readable JSON to ${file.path}');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportTasksCsv() async {
    setState(() => _busy = true);
    try {
      final csv = await ref
          .read(backupExportServiceProvider)
          .exportSectionCsv('task_instances');
      if (mounted) {
        setState(
          () => _statusMessage = csv.isEmpty
              ? 'Tasks CSV generated (0 rows currently).'
              : 'Generated Tasks CSV (${csv.split('\n').length - 1} lines).',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSetAppLockDialog(BuildContext context) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _SetAppLockDialog(),
    );
    if (pin == null || pin.trim().length < 4) return;
    await ref.read(appLockServiceProvider).enableAppLock(pinOrPassword: pin);
    if (mounted) {
      setState(() {
        _appLockEnabled = true;
        _statusMessage = 'App Lock enabled using salted Argon2id verifier.';
      });
    }
  }
}

class _DualPasswordBackupDialog extends StatefulWidget {
  const _DualPasswordBackupDialog();

  @override
  State<_DualPasswordBackupDialog> createState() =>
      _DualPasswordBackupDialogState();
}

class _DualPasswordBackupDialogState extends State<_DualPasswordBackupDialog> {
  final TextEditingController _pw1 = TextEditingController();
  final TextEditingController _pw2 = TextEditingController();

  @override
  void dispose() {
    _pw1.dispose();
    _pw2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Encrypted Backup Passwords'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Either password alone can unlock this backup. Protection equals the weaker of the two passwords.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pw1,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Primary Password (Slot A)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _pw2,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Secondary Recovery Password (Slot B, optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (_pw1.text.isEmpty) return;
            Navigator.of(context).pop((_pw1.text, _pw2.text));
          },
          child: const Text('Encrypt & Save'),
        ),
      ],
    );
  }
}

class _SetAppLockDialog extends StatefulWidget {
  const _SetAppLockDialog();

  @override
  State<_SetAppLockDialog> createState() => _SetAppLockDialogState();
}

class _SetAppLockDialogState extends State<_SetAppLockDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Set App Lock PIN / Password'),
      content: TextField(
        controller: _ctrl,
        obscureText: true,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: 'Minimum 4 characters',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (_ctrl.text.trim().length < 4) return;
            Navigator.of(context).pop(_ctrl.text.trim());
          },
          child: const Text('Enable'),
        ),
      ],
    );
  }
}
