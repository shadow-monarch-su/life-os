import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_backup_helper.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/activity/activity_log_service.dart';
import '../../../core/services/settings/settings_service.dart';
import '../../../core/utils/id_generator.dart';
import 'package:drift/drift.dart' show Value;

/// Persistent offline Settings screen managing Appearance (Light/Dark/System &
/// Reduce Transparency), Profile Name, Quiet Hours, Notification Preferences,
/// and SQLite Database Health / Local Safety Backup.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _nameSeeded = false;
  bool _backingUp = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final settingsAsync = ref.watch(settingsStreamProvider);
    final healthAsync = ref.watch(databaseHealthProvider);
    final pendingSyncAsync = ref.watch(pendingSyncCountProvider);
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    final settings = settingsAsync.asData?.value ?? const LifeOsSettings();
    if (!_nameSeeded && settingsAsync.hasValue) {
      _nameController.text = settings.displayName;
      _nameSeeded = true;
    }

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsSpacing.desktopMaxContentWidth,
          ),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              LifeOsSpacing.screenMargin,
              16,
              LifeOsSpacing.screenMargin,
              bottomReserve,
            ),
            children: [
              Text(
                'Settings',
                style: LifeOsTypography.largeTitle.copyWith(
                  color: theme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'All preferences persist offline in your local SQLite database.',
                style: LifeOsTypography.secondary.copyWith(
                  color: theme.textSecondary,
                ),
              ),
              const SizedBox(height: LifeOsSpacing.sectionGap),

              // Appearance Card
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: LifeOsTypography.sectionTitle.copyWith(
                        color: theme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.cardPadding),
                    LifeOsSegmentedControl<ThemeMode>(
                      selected: settings.themeMode,
                      onChanged: (mode) =>
                          ref.read(settingsServiceProvider).setThemeMode(mode),
                      segments: const [
                        LifeOsSegment(
                          value: ThemeMode.system,
                          label: 'System',
                          icon: LucideIcons.sunMoon,
                        ),
                        LifeOsSegment(
                          value: ThemeMode.light,
                          label: 'Light',
                          icon: LucideIcons.sunMedium,
                        ),
                        LifeOsSegment(
                          value: ThemeMode.dark,
                          label: 'Dark',
                          icon: LucideIcons.moon,
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsSpacing.cardPadding),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Reduce Transparency',
                                style: LifeOsTypography.bodyMedium.copyWith(
                                  color: theme.textPrimary,
                                ),
                              ),
                              Text(
                                'Disables backdrop blur for maximum frame rate and high contrast.',
                                style: LifeOsTypography.secondary.copyWith(
                                  color: theme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: LifeOsSpacing.md),
                        LifeOsSwitch(
                          value: settings.reduceTransparency,
                          semanticLabel: 'Reduce Transparency',
                          onChanged: (v) => ref
                              .read(settingsServiceProvider)
                              .setReduceTransparency(v),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.cardPadding),

              // Workspace Identity Card
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace Profile',
                      style: LifeOsTypography.sectionTitle.copyWith(
                        color: theme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nameController,
                            decoration: const InputDecoration(
                              hintText: 'Display name shown on Dashboard',
                            ),
                            onSubmitted: _saveDisplayName,
                          ),
                        ),
                        const SizedBox(width: LifeOsSpacing.md),
                        LifeOsSecondaryButton(
                          label: 'Save',
                          onPressed: () =>
                              _saveDisplayName(_nameController.text),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.cardPadding),

              // Offline Quiet Hours & Notification Controls
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quiet Hours & Reminders',
                      style: LifeOsTypography.sectionTitle.copyWith(
                        color: theme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Quiet Hours (${settings.quietHoursStart} – ${settings.quietHoursEnd})',
                                style: LifeOsTypography.bodyMedium.copyWith(
                                  color: theme.textPrimary,
                                ),
                              ),
                              Text(
                                'Defers offline reminders automatically until quiet hours end.',
                                style: LifeOsTypography.secondary.copyWith(
                                  color: theme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: LifeOsSpacing.md),
                        LifeOsSwitch(
                          value: settings.quietHoursEnabled,
                          semanticLabel: 'Quiet Hours',
                          onChanged: (enabled) => ref
                              .read(settingsServiceProvider)
                              .setQuietHours(enabled: enabled),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.cardPadding),

              // Core System Tools Navigation Card
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace Services',
                      style: LifeOsTypography.sectionTitle.copyWith(
                        color: theme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.sm),
                    _SettingsNavRow(
                      icon: LucideIcons.tag,
                      title: 'Tags Manager',
                      subtitle: 'Create, rename, merge, and organize tags',
                      onTap: () => context.push('/tags'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.bell,
                      title: 'Notification Center',
                      subtitle: 'Offline reminders, snooze, and read status',
                      onTap: () => context.push('/notifications'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.activity,
                      title: 'Activity History',
                      subtitle: 'Significant workspace and backup audit log',
                      onTap: () => context.push('/activity'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.trash2,
                      title: 'Trash (6-Month Retention)',
                      subtitle: 'Restore or permanently purge deleted items',
                      onTap: () => context.push('/trash'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.layoutTemplate,
                      title: 'Template Library',
                      subtitle: 'Reusable blueprints across built-in & custom sections',
                      onTap: () => context.push('/templates'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.workflow,
                      title: 'Offline Automations',
                      subtitle: 'Trigger → Conditions → Actions with loop protection',
                      onTap: () => context.push('/automations'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.chartColumnIncreasing,
                      title: 'Unified Analytics & Relationships',
                      subtitle: 'Cross-module metrics & entity link graph',
                      onTap: () => context.push('/analytics'),
                    ),
                    const Divider(),
                    _SettingsNavRow(
                      icon: LucideIcons.shieldCheck,
                      title: 'Backup, Sync & Security',
                      subtitle: 'AES-256-GCM dual-password backups, Drive sync & App Lock',
                      onTap: () => context.push('/backup-sync'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: LifeOsSpacing.cardPadding),

              // Local Database & Safety Backup Diagnostics
              LifeOsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Local SQLite & Safety Backup',
                      style: LifeOsTypography.sectionTitle.copyWith(
                        color: theme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                    healthAsync.when(
                      data: (h) => Column(
                        children: [
                          _DiagRow(
                            label: 'Schema Version',
                            value: 'v${h.schemaVersion}',
                          ),
                          _DiagRow(
                            label: 'Integrity Check',
                            value: h.integrityOk ? 'OK (Verified)' : 'Issue',
                            valueColor:
                                h.integrityOk ? theme.emerald : theme.red,
                          ),
                          _DiagRow(
                            label: 'Journal Mode / Foreign Keys',
                            value:
                                '${h.journalMode.toUpperCase()} · ${h.foreignKeysEnabled ? 'FK ON' : 'FK OFF'}',
                          ),
                          _DiagRow(
                            label: 'Pending Sync Journal Entries',
                            value:
                                '${pendingSyncAsync.asData?.value ?? h.pendingSyncEntries}',
                          ),
                          _DiagRow(
                            label: 'Recorded Safety Backups',
                            value: '${h.recordedBackups}',
                          ),
                        ],
                      ),
                      loading: () => Text(
                        'Checking database integrity…',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                      ),
                      error: (err, _) => Text(
                        'Diagnostics unavailable: $err',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.red),
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.cardPadding),
                    LifeOsPrimaryButton(
                      label: _backingUp
                          ? 'Creating Verified Snapshot…'
                          : 'Create Local Safety Backup',
                      icon: LucideIcons.shieldCheck,
                      expanded: true,
                      onPressed: _backingUp ? null : _createManualSafetyBackup,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveDisplayName(String value) async {
    await ref.read(settingsServiceProvider).setDisplayName(value);
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Display name saved locally.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _createManualSafetyBackup() async {
    setState(() => _backingUp = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final backupDir = await AppDatabase.resolveDefaultBackupDirectory();
      final result = await DatabaseBackupHelper.createSafetySnapshot(
        database: db,
        backupDirectory: backupDir,
        prefix: 'manual_safety',
      );
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final backupId = IdGenerator.nextId();
      await db.into(db.backupHistories).insert(
            BackupHistoriesCompanion.insert(
              id: backupId,
              backupType: 'manual',
              location: 'local',
              fileName: result.fileName,
              formatVersion: const Value(1),
              byteSize: Value(result.byteSize),
              sha256: Value(result.sha256Hex),
              createdAt: nowIso,
              verifiedAt: Value(nowIso),
            ),
          );
      await ref.read(activityLogServiceProvider).record(
            module: 'settings',
            action: ActivityAction.backup,
            entityType: 'backup',
            entityId: backupId,
            summary: 'Created verified local SQLite safety backup (${result.fileName})',
          );
      ref.invalidate(databaseHealthProvider);

      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Verified local safety backup created (${(result.byteSize / 1024).toStringAsFixed(1)} KB).',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Safety backup failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }
}

class _SettingsNavRow extends StatelessWidget {
  const _SettingsNavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return LifeOsPressable(
      onTap: onTap,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: theme.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: LifeOsTypography.bodyMedium
                        .copyWith(color: theme.textPrimary),
                  ),
                  Text(
                    subtitle,
                    style: LifeOsTypography.secondary
                        .copyWith(color: theme.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: theme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagRow extends StatelessWidget {
  const _DiagRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: LifeOsTypography.secondary
                  .copyWith(color: theme.textSecondary),
            ),
          ),
          Text(
            value,
            style: LifeOsTypography.secondary.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor ?? theme.textPrimary,
              fontFeatures: LifeOsTypography.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
