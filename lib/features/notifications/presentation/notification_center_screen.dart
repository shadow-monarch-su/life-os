import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../../core/providers/core_providers.dart';

/// 100% Offline Notification Center supporting read/unread filtering, snooze,
/// quiet-hours deferral, and custom reminder creation.
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState
    extends ConsumerState<NotificationCenterScreen> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final service = ref.watch(notificationCenterServiceProvider);
    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

    return Scaffold(
      backgroundColor: theme.background,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: LifeOsSpacing.desktopMaxContentWidth,
            ),
            child: StreamBuilder<List<AppNotification>>(
              stream: service.watchNotifications(unreadOnly: _unreadOnly),
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <AppNotification>[];
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    LifeOsSpacing.screenMargin,
                    16,
                    LifeOsSpacing.screenMargin,
                    bottomReserve,
                  ),
                  children: [
                    Row(
                      children: [
                        if (Navigator.of(context).canPop()) ...[
                          LifeOsGlassIconButton(
                            icon: LucideIcons.chevronLeft,
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: LifeOsSpacing.md),
                        ],
                        Expanded(
                          child: Text(
                            'Notifications',
                            style: LifeOsTypography.largeTitle.copyWith(
                              color: theme.textPrimary,
                            ),
                          ),
                        ),
                        LifeOsSecondaryButton(
                          label: 'New',
                          icon: LucideIcons.plus,
                          onPressed: _showCreateReminderDialog,
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsSpacing.cardPadding),
                    Row(
                      children: [
                        Expanded(
                          child: LifeOsSegmentedControl<bool>(
                            selected: _unreadOnly,
                            onChanged: (v) => setState(() => _unreadOnly = v),
                            segments: const [
                              LifeOsSegment(value: false, label: 'All'),
                              LifeOsSegment(value: true, label: 'Unread'),
                            ],
                          ),
                        ),
                        const SizedBox(width: LifeOsSpacing.md),
                        LifeOsSecondaryButton(
                          label: 'Mark all read',
                          onPressed: items.any((n) => !n.isRead)
                              ? () => service.markAllRead()
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: LifeOsSpacing.sectionGap),
                    if (items.isEmpty)
                      LifeOsCard(
                        child: Column(
                          children: [
                            Icon(
                              LucideIcons.bell,
                              size: 32,
                              color: theme.textTertiary,
                            ),
                            const SizedBox(height: LifeOsSpacing.md),
                            Text(
                              _unreadOnly
                                  ? 'No unread notifications'
                                  : 'No reminders scheduled',
                              style: LifeOsTypography.cardTitle
                                  .copyWith(color: theme.textPrimary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Offline reminders respect your Quiet Hours and per-module preferences in Settings.',
                              style: LifeOsTypography.secondary
                                  .copyWith(color: theme.textSecondary),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      for (final item in items)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: LifeOsSpacing.md),
                          child: LifeOsCard(
                            isSecondary: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (!item.isRead)
                                      Container(
                                        width: 8,
                                        height: 8,
                                        margin: const EdgeInsets.only(right: 8),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: theme.accent,
                                        ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: LifeOsTypography.cardTitle
                                            .copyWith(color: theme.textPrimary),
                                      ),
                                    ),
                                    Text(
                                      item.module,
                                      style: LifeOsTypography.caption
                                          .copyWith(color: theme.textSecondary),
                                    ),
                                  ],
                                ),
                                if (item.body.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    item.body,
                                    style: LifeOsTypography.secondary
                                        .copyWith(color: theme.textSecondary),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    if (!item.isRead)
                                      LifeOsSecondaryButton(
                                        label: 'Mark read',
                                        onPressed: () =>
                                            service.markRead(item.id),
                                      ),
                                    LifeOsSecondaryButton(
                                      label: 'Snooze 1h',
                                      onPressed: () => service.snooze(
                                        notificationId: item.id,
                                        duration: const Duration(hours: 1),
                                      ),
                                    ),
                                    LifeOsSecondaryButton(
                                      label: 'Dismiss',
                                      onPressed: () => service.dismiss(item.id),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateReminderDialog() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (ctx) => const _CreateReminderDialog(),
    );

    if (result != null && result.$1.trim().isNotEmpty) {
      await ref.read(notificationCenterServiceProvider).scheduleReminder(
            module: 'custom',
            title: result.$1.trim(),
            body: result.$2.trim(),
            scheduledForLocal: DateTime.now().add(const Duration(hours: 1)),
          );
    }
  }
}

class _CreateReminderDialog extends StatefulWidget {
  const _CreateReminderDialog();

  @override
  State<_CreateReminderDialog> createState() => _CreateReminderDialogState();
}

class _CreateReminderDialogState extends State<_CreateReminderDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _bodyCtrl = TextEditingController();

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Offline Reminder'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(hintText: 'Reminder title'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bodyCtrl,
            decoration:
                const InputDecoration(hintText: 'Optional details/notes'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop((_titleCtrl.text, _bodyCtrl.text)),
          child: const Text('Schedule'),
        ),
      ],
    );
  }
}
