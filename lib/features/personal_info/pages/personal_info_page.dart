import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/entrance.dart';
import 'package:streak/core/widgets/glass.dart';
import 'package:streak/features/personal_info/data/personal_info_entry.dart';
import 'package:streak/features/personal_info/state/personal_info_controller.dart';
import 'package:streak/features/personal_info/widgets/personal_info_sheet.dart';

class PersonalInfoPage extends StatefulWidget {
  const PersonalInfoPage({super.key});

  @override
  State<PersonalInfoPage> createState() => _PersonalInfoPageState();
}

class _PersonalInfoPageState extends State<PersonalInfoPage> {
  static const _ungroupedLabel = '未分组';

  PersonalInfoGroup _activeGroup = PersonalInfoGroup.address;
  final Set<String> _revealedIds = {};
  final Set<String> _collapsedTags = {};
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searching = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Multi-keyword case-insensitive search across all fields & tags.
  bool _matchesQuery(PersonalInfoEntry e, String q) {
    final trimmed = q.trim();
    if (trimmed.isEmpty) return true;
    final tokens = trimmed
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return true;

    final haystack = StringBuffer()
      ..write(e.group.label)
      ..write(' ')
      ..write(e.title)
      ..write(' ')
      ..write(e.subTag)
      ..write(' ')
      ..write(e.recipient)
      ..write(' ')
      ..write(e.phone)
      ..write(' ')
      ..write(e.detail)
      ..write(' ')
      ..write(e.note);
    for (final s in e.specs) {
      haystack
        ..write(' ')
        ..write(s.label)
        ..write(' ')
        ..write(s.value);
    }
    final text = haystack.toString().toLowerCase();
    return tokens.every(text.contains);
  }

  Future<void> _copyText(String text, String label) async {
    final clean = text.trim();
    if (clean.isEmpty) {
      AppSnackbar.warning(context, '暂无可复制内容');
      return;
    }
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) return;
    AppSnackbar.success(context, '已复制「$label」');
  }

  Future<void> _confirmDelete(
    PersonalInfoController ctrl,
    PersonalInfoEntry entry,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '删除档案',
      message: '确定删除「${entry.title}」吗？',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) await ctrl.deleteEntry(entry.id);
  }

  Future<void> _showEntryActions(
    PersonalInfoController ctrl,
    PersonalInfoEntry entry,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(LucideIcons.pencil, size: 19),
              title: const Text('编辑'),
              onTap: () => Navigator.of(sheetCtx).pop('edit'),
            ),
            ListTile(
              leading: Icon(
                LucideIcons.trash2,
                size: 19,
                color: context.colors.error,
              ),
              title: Text(
                '删除',
                style: TextStyle(color: context.colors.error),
              ),
              onTap: () => Navigator.of(sheetCtx).pop('delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'edit') {
      await showPersonalInfoSheet(context, editing: entry);
    } else if (action == 'delete') {
      await _confirmDelete(ctrl, entry);
    }
  }

  List<(String tag, List<PersonalInfoEntry> items)> _groupByTag(
    List<PersonalInfoEntry> entries,
  ) {
    final grouped = <String, List<PersonalInfoEntry>>{};
    for (final e in entries) {
      final tag = e.subTag.trim().isEmpty ? _ungroupedLabel : e.subTag.trim();
      grouped.putIfAbsent(tag, () => []).add(e);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == _ungroupedLabel) return 1;
        if (b == _ungroupedLabel) return -1;
        return a.compareTo(b);
      });
    return [for (final k in keys) (k, grouped[k]!)];
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<PersonalInfoController>();
    final isGlobalSearch = _searching && _query.isNotEmpty;
    final source =
        isGlobalSearch ? ctrl.entries : ctrl.entriesByGroup(_activeGroup);
    final items = source
        .where((e) => _matchesQuery(e, _query))
        .toList(growable: false);
    final groups = _groupByTag(items);
    final scheme = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('档案'),
        actions: [
          GlassIconButton(
            icon: _searching ? LucideIcons.x : LucideIcons.search,
            tooltip: _searching ? '关闭搜索' : '全局搜索档案',
            onTap: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _searchCtrl.clear();
                _query = '';
              }
            }),
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            icon: LucideIcons.plus,
            tooltip: '新增档案',
            onTap: () => showPersonalInfoSheet(
              context,
              initialGroup: _activeGroup,
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: context.pagePadding(16, 8, 16, 108),
        children: [
          if (_searching) ...[
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: '全局搜索档案',
                prefixIcon: const Icon(LucideIcons.search, size: 17),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () => setState(() {
                          _searchCtrl.clear();
                          _query = '';
                        }),
                      )
                    : null,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 12),
          ],
          if (!isGlobalSearch) ...[
            Entrance(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    for (final g in PersonalInfoGroup.values)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _activeGroup = g),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _activeGroup == g
                                  ? scheme.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              g.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: _activeGroup == g
                                    ? scheme.onPrimary
                                    : context.tokens.muted,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (items.isEmpty)
            Entrance(
              index: 1,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Icon(
                        LucideIcons.idCard,
                        size: 34,
                        color: context.tokens.muted,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isGlobalSearch
                            ? '未找到匹配的档案'
                            : '暂无${_activeGroup.label}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!isGlobalSearch)
                        FilledButton.icon(
                          onPressed: () => showPersonalInfoSheet(
                            context,
                            initialGroup: _activeGroup,
                          ),
                          icon: const Icon(LucideIcons.plus, size: 16),
                          label: Text('添加${_activeGroup.label}'),
                        ),
                    ],
                  ),
                ),
              ),
            )
          else
            for (final (tag, groupItems) in groups) ...[
              _CollapsibleTagHeader(
                tag: tag,
                count: groupItems.length,
                collapsed: !isGlobalSearch &&
                    _collapsedTags.contains('${_activeGroup.name}:$tag'),
                onToggle: () {
                  if (isGlobalSearch) return;
                  setState(() {
                    final key = '${_activeGroup.name}:$tag';
                    if (!_collapsedTags.remove(key)) {
                      _collapsedTags.add(key);
                    }
                  });
                },
              ),
              if (isGlobalSearch ||
                  !_collapsedTags.contains('${_activeGroup.name}:$tag')) ...[
                const SizedBox(height: 6),
                for (final entry in groupItems) ...[
                  _PersonalInfoCard(
                    entry: entry,
                    showGroupBadge: isGlobalSearch,
                    revealed: !entry.sensitive || _revealedIds.contains(entry.id),
                    onToggleReveal: entry.sensitive
                        ? () => setState(() {
                              if (!_revealedIds.remove(entry.id)) {
                                _revealedIds.add(entry.id);
                              }
                            })
                        : null,
                    onCopyAll: () => _copyText(entry.copyText, entry.title),
                    onCopyField: (text, fieldLabel) =>
                        _copyText(text, fieldLabel),
                    onEdit: () =>
                        showPersonalInfoSheet(context, editing: entry),
                    onLongPress: () => _showEntryActions(ctrl, entry),
                  ),
                  const SizedBox(height: 8),
                ],
              ] else
                const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _CollapsibleTagHeader extends StatelessWidget {
  const _CollapsibleTagHeader({
    required this.tag,
    required this.count,
    required this.collapsed,
    required this.onToggle,
  });

  final String tag;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        child: Row(
          children: [
            Icon(
              collapsed ? LucideIcons.chevronRight : LucideIcons.chevronDown,
              size: 18,
              color: muted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonalInfoCard extends StatelessWidget {
  const _PersonalInfoCard({
    required this.entry,
    required this.showGroupBadge,
    required this.revealed,
    required this.onToggleReveal,
    required this.onCopyAll,
    required this.onCopyField,
    required this.onEdit,
    required this.onLongPress,
  });

  final PersonalInfoEntry entry;
  final bool showGroupBadge;
  final bool revealed;
  final VoidCallback? onToggleReveal;
  final VoidCallback onCopyAll;
  final void Function(String text, String label) onCopyField;
  final VoidCallback onEdit;
  final VoidCallback onLongPress;

  IconData get _icon => switch (entry.group) {
        PersonalInfoGroup.address => LucideIcons.mapPin,
        PersonalInfoGroup.size => LucideIcons.ruler,
        PersonalInfoGroup.custom => LucideIcons.bookmark,
      };

  Widget _buildAddressCard(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final contact = [entry.recipient, entry.phone]
        .where((s) => s.isNotEmpty)
        .join(' ');

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEdit,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 54,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        entry.title,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                          height: 1.2,
                        ),
                      ),
                      if (showGroupBadge) ...[
                        const SizedBox(height: 2),
                        Text(
                          entry.group.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 10, color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
                VerticalDivider(
                  width: 14,
                  thickness: 1,
                  indent: 2,
                  endIndent: 2,
                  color: scheme.outlineVariant.withValues(alpha: 0.45),
                ),
                Expanded(
                  child: !revealed
                      ? Text(
                          '••••••••••••',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (contact.isNotEmpty)
                              Text(
                                contact,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                  height: 1.25,
                                ),
                              ),
                            if (entry.detail.isNotEmpty) ...[
                              if (contact.isNotEmpty) const SizedBox(height: 2),
                              Text(
                                entry.detail,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.3,
                                  color:
                                      scheme.onSurface.withValues(alpha: 0.82),
                                ),
                              ),
                            ],
                            if (entry.note.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                entry.note,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                            ],
                          ],
                        ),
                ),
                if (onToggleReveal != null)
                  IconButton(
                    tooltip: revealed ? '隐藏' : '显示',
                    icon: Icon(
                      revealed ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 16,
                      color: muted,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onToggleReveal,
                  ),
                IconButton(
                  tooltip: '复制地址',
                  icon: Icon(
                    LucideIcons.copy,
                    size: 16,
                    color: scheme.primary,
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: onCopyAll,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (entry.group == PersonalInfoGroup.address) {
      return _buildAddressCard(context);
    }

    final scheme = context.colors;
    final muted = context.tokens.muted;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEdit,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(_icon, size: 15, color: scheme.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        if (showGroupBadge) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              entry.group.label,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: muted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onToggleReveal != null)
                    IconButton(
                      tooltip: revealed ? '隐藏敏感内容' : '显示敏感内容',
                      icon: Icon(
                        revealed ? LucideIcons.eyeOff : LucideIcons.eye,
                        size: 16,
                        color: muted,
                      ),
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: onToggleReveal,
                    ),
                  IconButton(
                    tooltip: '复制整卡',
                    icon: Icon(
                      LucideIcons.copy,
                      size: 16,
                      color: scheme.primary,
                    ),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: onCopyAll,
                  ),
                ],
              ),
              if (!revealed) ...[
                const SizedBox(height: 5),
                Text(
                  '••••••••••••',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
              ] else ...[
                if (entry.group == PersonalInfoGroup.custom &&
                    entry.detail.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.detail,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '复制此项',
                        icon: Icon(
                          LucideIcons.copy,
                          size: 15,
                          color: scheme.primary,
                        ),
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 30,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () => onCopyField(entry.detail, entry.title),
                      ),
                    ],
                  ),
                ],
                if (entry.group == PersonalInfoGroup.custom &&
                    entry.specs.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  for (var i = 0; i < entry.specs.length; i++) ...[
                    if (i > 0) const SizedBox(height: 4),
                    _CompactCustomSpecRow(
                      spec: entry.specs[i],
                      onCopy: () => onCopyField(
                        entry.specs[i].value.isNotEmpty
                            ? entry.specs[i].value
                            : entry.specs[i].label,
                        entry.specs[i].label.isNotEmpty
                            ? entry.specs[i].label
                            : entry.title,
                      ),
                    ),
                  ],
                ],
                if (entry.group == PersonalInfoGroup.size &&
                    entry.specs.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final spec in entry.specs)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurface,
                                ),
                                children: [
                                  if (spec.label.isNotEmpty)
                                    TextSpan(
                                      text: '${spec.label} ',
                                      style: TextStyle(
                                        color: muted,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  TextSpan(
                                    text: spec.value,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (entry.note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    entry.note,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactCustomSpecRow extends StatelessWidget {
  const _CompactCustomSpecRow({
    required this.spec,
    required this.onCopy,
  });

  final InfoSpecField spec;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final hasBoth = spec.label.isNotEmpty && spec.value.isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(9, 4, 0, 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          if (hasBoth) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                spec.value,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                  height: 1.25,
                ),
              ),
            ),
          ] else
            Expanded(
              child: Text(
                spec.value.isNotEmpty ? spec.value : spec.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                  height: 1.25,
                ),
              ),
            ),
          IconButton(
            tooltip: '单独复制',
            icon: Icon(
              LucideIcons.copy,
              size: 15,
              color: scheme.primary,
            ),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(
              minWidth: 34,
              minHeight: 30,
            ),
            padding: EdgeInsets.zero,
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}
