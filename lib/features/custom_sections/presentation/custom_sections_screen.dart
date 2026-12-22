import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/design_system/design_system.dart';
import '../../advanced/advanced_providers.dart';
import '../data/custom_section_repository.dart';

/// Full No-Code Custom Section Builder UI (Section 5J — CSB-01..04):
/// - Create custom database sections without code
/// - Add typed fields across all 11 types (Text, Long Text, Number, Date,
///   Checkbox, Select, Multi-Select, URL, Files, Images, Relationship)
/// - Switch across all 5 views: List, Gallery, Table, Calendar, Board
/// - Promote Quick Notes routed to Custom Section directly into records
class CustomSectionsScreen extends ConsumerStatefulWidget {
  const CustomSectionsScreen({super.key});

  @override
  ConsumerState<CustomSectionsScreen> createState() =>
      _CustomSectionsScreenState();
}

class _CustomSectionsScreenState extends ConsumerState<CustomSectionsScreen> {
  String? _activeSectionId;
  CustomViewType _activeView = CustomViewType.list;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    final repo = ref.watch(customSectionRepositoryProvider);
    final sections = ref.watch(customSectionsProvider).asData?.value ??
        const <CustomSectionSchema>[];
    final routedCustomNotes =
        ref.watch(routedCustomNotesProvider).asData?.value ?? const <Note>[];

    CustomSectionSchema? active;
    if (sections.isNotEmpty) {
      active = sections.firstWhere(
        (s) => s.section.id == _activeSectionId,
        orElse: () => sections.first,
      );
    }

    final layout = LifeOsLayoutClass.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomReserve = layout.usesSidebarNavigation ? 32.0 : 120.0;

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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Custom Sections',
                      style: LifeOsTypography.largeTitle
                          .copyWith(color: theme.textPrimary),
                    ),
                  ),
                  LifeOsSecondaryButton(
                    label: 'New Section',
                    icon: LucideIcons.plus,
                    onPressed: () => _openCreateSectionDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: LifeOsSpacing.md),

              if (sections.isEmpty)
                LifeOsCard(
                  child: Column(
                    children: [
                      Icon(
                        LucideIcons.layers,
                        size: 32,
                        color: theme.textTertiary,
                      ),
                      const SizedBox(height: LifeOsSpacing.md),
                      Text(
                        'Build any database section without code',
                        style: LifeOsTypography.cardTitle
                            .copyWith(color: theme.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Define custom schemas with 11 field types and visualize them in List, Gallery, Table, Calendar, or Board views — all searchable offline.',
                        style: LifeOsTypography.secondary
                            .copyWith(color: theme.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: LifeOsSpacing.md),
                      LifeOsPrimaryButton(
                        label: 'Create First Section',
                        icon: LucideIcons.plus,
                        onPressed: () => _openCreateSectionDialog(context),
                      ),
                    ],
                  ),
                )
              else ...[
                // Section selector bar
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final schema in sections) ...[
                        LifeOsFilterChip(
                          label: schema.section.name,
                          leadingIcon: schema.section.isFavorite
                              ? LucideIcons.star
                              : LucideIcons.layers,
                          selected: active?.section.id == schema.section.id,
                          onTap: () => setState(
                            () => _activeSectionId = schema.section.id,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: LifeOsSpacing.md),

                if (active != null) ...[
                  // Active Section Toolbar + Schema Builder Actions
                  LifeOsCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    active.section.name,
                                    style: LifeOsTypography.sectionTitle
                                        .copyWith(color: theme.textPrimary),
                                  ),
                                  Text(
                                    '${active.fields.length} custom field(s) · Full offline FTS5 search',
                                    style: LifeOsTypography.caption
                                        .copyWith(color: theme.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Favorite Section',
                              onPressed: () => repo
                                  .toggleFavoriteSection(active!.section.id),
                              icon: Icon(
                                LucideIcons.star,
                                size: 18,
                                color: active.section.isFavorite
                                    ? theme.amber
                                    : theme.textTertiary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            LifeOsPrimaryButton(
                              label: 'Add Record',
                              icon: LucideIcons.plus,
                              onPressed: () =>
                                  _openAddRecordDialog(context, active!),
                            ),
                            LifeOsSecondaryButton(
                              label: 'Add Field',
                              icon: LucideIcons.columns3,
                              onPressed: () =>
                                  _openAddFieldDialog(context, active!.section.id),
                            ),
                          ],
                        ),
                        if (active.fields.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final f in active.fields)
                                LifeOsFilterChip(
                                  label:
                                      '${f.name} (${CustomFieldType.fromString(f.fieldType).label})',
                                  selected: false,
                                  onTap: () {},
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  if (routedCustomNotes.isNotEmpty) ...[
                    LifeOsCard(
                      isSecondary: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Quick Notes Routed Here (${routedCustomNotes.length})',
                            style: LifeOsTypography.caption
                                .copyWith(color: theme.accent),
                          ),
                          const SizedBox(height: 6),
                          for (final note in routedCustomNotes.take(3))
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    note.title,
                                    style: LifeOsTypography.secondary
                                        .copyWith(color: theme.textPrimary),
                                  ),
                                ),
                                LifeOsSecondaryButton(
                                  label: 'Add Record',
                                  onPressed: () => repo.createRecord(
                                    sectionId: active!.section.id,
                                    primaryTitle: note.title,
                                    sourceNoteId: note.id,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: LifeOsSpacing.md),
                  ],

                  // 5 View Mode Switcher: List | Gallery | Table | Calendar | Board
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final v in CustomViewType.values) ...[
                          LifeOsFilterChip(
                            label: v.label,
                            selected: _activeView == v,
                            onTap: () => setState(() => _activeView = v),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: LifeOsSpacing.md),

                  StreamBuilder<List<ParsedCustomRecord>>(
                    stream: repo.watchRecords(active.section.id),
                    builder: (context, snap) {
                      final records = snap.data ?? const <ParsedCustomRecord>[];
                      if (records.isEmpty) {
                        return LifeOsCard(
                          child: Text(
                            'No records yet in "${active!.section.name}". Tap Add Record to create your first entry.',
                            style: LifeOsTypography.secondary
                                .copyWith(color: theme.textSecondary),
                          ),
                        );
                      }
                      return _buildRecordsView(
                        context: context,
                        schema: active!,
                        records: records,
                        repo: repo,
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecordsView({
    required BuildContext context,
    required CustomSectionSchema schema,
    required List<ParsedCustomRecord> records,
    required CustomSectionRepository repo,
  }) {
    final theme = context.lifeOs;
    switch (_activeView) {
      case CustomViewType.list:
        return Column(
          children: [
            for (final rec in records)
              Padding(
                padding: const EdgeInsets.only(bottom: LifeOsSpacing.sm),
                child: _CustomRecordCard(
                  schema: schema,
                  record: rec,
                  onTrash: () => repo.moveRecordToTrash(rec.record.id),
                ),
              ),
          ],
        );

      case CustomViewType.gallery:
        return LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 700 ? 2 : 1;
            return Wrap(
              spacing: LifeOsSpacing.md,
              runSpacing: LifeOsSpacing.md,
              children: [
                for (final rec in records)
                  SizedBox(
                    width: cols == 2
                        ? (constraints.maxWidth - LifeOsSpacing.md) / 2
                        : constraints.maxWidth,
                    child: _CustomRecordCard(
                      schema: schema,
                      record: rec,
                      onTrash: () => repo.moveRecordToTrash(rec.record.id),
                    ),
                  ),
              ],
            );
          },
        );

      case CustomViewType.table:
        return LifeOsCard(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                const DataColumn(label: Text('Title')),
                for (final f in schema.fields) DataColumn(label: Text(f.name)),
              ],
              rows: [
                for (final rec in records)
                  DataRow(
                    cells: [
                      DataCell(Text(rec.record.primaryTitle)),
                      for (final f in schema.fields)
                        DataCell(Text('${rec.values[f.id] ?? '—'}')),
                    ],
                  ),
              ],
            ),
          ),
        );

      case CustomViewType.calendar:
        final dateField = schema.fields
            .where((f) => f.fieldType == CustomFieldType.date.dbValue)
            .firstOrNull;
        final grouped = <String, List<ParsedCustomRecord>>{};
        for (final r in records) {
          final key = (dateField != null ? r.values[dateField.id]?.toString() : null) ??
              r.record.createdAt.substring(0, 10);
          grouped.putIfAbsent(key, () => []).add(r);
        }
        final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final dateKey in sortedDates) ...[
              Text(
                dateKey,
                style: LifeOsTypography.caption.copyWith(
                  color: theme.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (final rec in grouped[dateKey]!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _CustomRecordCard(
                    schema: schema,
                    record: rec,
                    onTrash: () => repo.moveRecordToTrash(rec.record.id),
                  ),
                ),
            ],
          ],
        );

      case CustomViewType.board:
        final selectField = schema.fields
            .where((f) => f.fieldType == CustomFieldType.select.dbValue)
            .firstOrNull;
        final groups = <String, List<ParsedCustomRecord>>{};
        for (final r in records) {
          final bucket = selectField != null
              ? (r.values[selectField.id]?.toString().trim().isNotEmpty == true
                  ? r.values[selectField.id].toString()
                  : 'Uncategorized')
              : 'All Items';
          groups.putIfAbsent(bucket, () => []).add(r);
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final entry in groups.entries)
                Container(
                  width: 280,
                  margin: const EdgeInsets.only(right: 12),
                  child: LifeOsCard(
                    isSecondary: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry.key} (${entry.value.length})',
                          style: LifeOsTypography.cardTitle
                              .copyWith(color: theme.accent),
                        ),
                        const SizedBox(height: 10),
                        for (final rec in entry.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _CustomRecordCard(
                              schema: schema,
                              record: rec,
                              onTrash: () =>
                                  repo.moveRecordToTrash(rec.record.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
    }
  }

  Future<void> _openCreateSectionDialog(BuildContext context) async {
    final res = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _CreateSectionDialog(),
    );
    if (res == null) return;
    final created = await ref
        .read(customSectionRepositoryProvider)
        .createSection(name: res.$1, description: res.$2);
    setState(() => _activeSectionId = created.id);
  }

  Future<void> _openAddFieldDialog(
    BuildContext context,
    String sectionId,
  ) async {
    final res = await showDialog<(String, CustomFieldType, List<String>)>(
      context: context,
      builder: (_) => const _AddFieldDialog(),
    );
    if (res == null) return;
    await ref.read(customSectionRepositoryProvider).addField(
          sectionId: sectionId,
          name: res.$1,
          fieldType: res.$2,
          selectOptions: res.$3,
        );
  }

  Future<void> _openAddRecordDialog(
    BuildContext context,
    CustomSectionSchema schema,
  ) async {
    final res = await showDialog<(String, Map<String, dynamic>)>(
      context: context,
      builder: (_) => _AddCustomRecordDialog(schema: schema),
    );
    if (res == null) return;
    await ref.read(customSectionRepositoryProvider).createRecord(
          sectionId: schema.section.id,
          primaryTitle: res.$1,
          fieldValues: res.$2,
        );
  }
}

class _CustomRecordCard extends StatelessWidget {
  const _CustomRecordCard({
    required this.schema,
    required this.record,
    required this.onTrash,
  });

  final CustomSectionSchema schema;
  final ParsedCustomRecord record;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final theme = context.lifeOs;
    return LifeOsCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  record.record.primaryTitle,
                  style: LifeOsTypography.cardTitle
                      .copyWith(color: theme.textPrimary),
                ),
              ),
              IconButton(
                tooltip: 'Move to Trash',
                onPressed: onTrash,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: theme.textTertiary,
                ),
              ),
            ],
          ),
          for (final field in schema.fields)
            if (record.values[field.id] != null &&
                record.values[field.id].toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${field.name}: ${record.values[field.id]}',
                  style: LifeOsTypography.secondary
                      .copyWith(color: theme.textSecondary),
                ),
              ),
        ],
      ),
    );
  }
}

class _CreateSectionDialog extends StatefulWidget {
  const _CreateSectionDialog();

  @override
  State<_CreateSectionDialog> createState() => _CreateSectionDialogState();
}

class _CreateSectionDialogState extends State<_CreateSectionDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Custom Section'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Section name (e.g. Sponsors, Gear, Books)',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(hintText: 'Description (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (_nameCtrl.text.trim().isEmpty) return;
            Navigator.of(context).pop((_nameCtrl.text.trim(), _descCtrl.text.trim()));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _AddFieldDialog extends StatefulWidget {
  const _AddFieldDialog();

  @override
  State<_AddFieldDialog> createState() => _AddFieldDialogState();
}

class _AddFieldDialogState extends State<_AddFieldDialog> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _optionsCtrl = TextEditingController();
  CustomFieldType _type = CustomFieldType.text;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _optionsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Typed Field'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Field name'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<CustomFieldType>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Field Type'),
              items: [
                for (final t in CustomFieldType.values)
                  DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              },
            ),
            if (_type == CustomFieldType.select ||
                _type == CustomFieldType.multiSelect) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _optionsCtrl,
                decoration: const InputDecoration(
                  hintText: 'Options (comma separated, e.g. Lead, Active, Paid)',
                ),
              ),
            ],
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
            if (_nameCtrl.text.trim().isEmpty) return;
            final opts = _optionsCtrl.text
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
            Navigator.of(context).pop((_nameCtrl.text.trim(), _type, opts));
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _AddCustomRecordDialog extends StatefulWidget {
  const _AddCustomRecordDialog({required this.schema});

  final CustomSectionSchema schema;

  @override
  State<_AddCustomRecordDialog> createState() => _AddCustomRecordDialogState();
}

class _AddCustomRecordDialogState extends State<_AddCustomRecordDialog> {
  final TextEditingController _titleCtrl = TextEditingController();
  final Map<String, TextEditingController> _fieldCtrls = {};
  final Map<String, bool> _boolValues = {};

  @override
  void initState() {
    super.initState();
    for (final f in widget.schema.fields) {
      if (f.fieldType == CustomFieldType.checkbox.dbValue) {
        _boolValues[f.id] = false;
      } else {
        _fieldCtrls[f.id] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    for (final c in _fieldCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('New ${widget.schema.section.name} Record'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'Record title'),
            ),
            for (final f in widget.schema.fields) ...[
              const SizedBox(height: 8),
              if (f.fieldType == CustomFieldType.checkbox.dbValue)
                Row(
                  children: [
                    Expanded(child: Text(f.name)),
                    LifeOsSwitch(
                      value: _boolValues[f.id] ?? false,
                      onChanged: (v) => setState(() => _boolValues[f.id] = v),
                    ),
                  ],
                )
              else
                TextField(
                  controller: _fieldCtrls[f.id],
                  decoration: InputDecoration(
                    labelText:
                        '${f.name} (${CustomFieldType.fromString(f.fieldType).label})',
                  ),
                ),
            ],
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
            if (_titleCtrl.text.trim().isEmpty) return;
            final values = <String, dynamic>{};
            for (final f in widget.schema.fields) {
              if (f.fieldType == CustomFieldType.checkbox.dbValue) {
                values[f.id] = _boolValues[f.id] ?? false;
              } else {
                final raw = _fieldCtrls[f.id]?.text.trim() ?? '';
                if (raw.isEmpty) continue;
                if (f.fieldType == CustomFieldType.number.dbValue) {
                  values[f.id] = num.tryParse(raw) ?? raw;
                } else if (f.fieldType == CustomFieldType.multiSelect.dbValue) {
                  values[f.id] = raw
                      .split(',')
                      .map((e) => e.trim())
                      .where((e) => e.isNotEmpty)
                      .toList();
                } else {
                  values[f.id] = raw;
                }
              }
            }
            Navigator.of(context).pop((_titleCtrl.text.trim(), values));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
