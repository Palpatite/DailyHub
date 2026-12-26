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
                    onDelete: () => _confirmDelete(ctrl, entry),
                  ),
                  const SizedBox(height: 10),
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
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          children: [
            Icon(
              collapsed ? LucideIcons.chevronRight : LucideIcons.chevronDown,
              size: 16,
              color: muted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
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
    required this.onDelete,
  });

  final PersonalInfoEntry entry;
  final bool showGroupBadge;
  final bool revealed;
  final VoidCallback? onToggleReveal;
  final VoidCallback onCopyAll;
  final void Function(String text, String label) onCopyField;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  IconData get _icon => switch (entry.group) {
        PersonalInfoGroup.address => LucideIcons.mapPin,
        PersonalInfoGroup.size => LucideIcons.ruler,
        PersonalInfoGroup.custom => LucideIcons.bookmark,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_icon, size: 16, color: scheme.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            entry.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        if (showGroupBadge) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              entry.group.label,
                              style: TextStyle(
                                fontSize: 11,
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
                        size: 17,
                        color: muted,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: onToggleReveal,
                    ),
                  IconButton(
                    tooltip: '复制整卡',
                    icon: Icon(
                      LucideIcons.copy,
                      size: 17,
                      color: scheme.primary,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onCopyAll,
                  ),
                  PopupMenuButton<String>(
                    icon: Icon(
                      LucideIcons.ellipsisVertical,
                      size: 17,
                      color: muted,
                    ),
                    onSelected: (v) {
                      if (v == 'edit') onEdit();
                      if (v == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('编辑')),
                      PopupMenuItem(value: 'delete', child: Text('删除')),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!revealed)
                Text(
                  '••••••••••••（点击眼睛查看，或点击复制图标）',
                  style: TextStyle(fontSize: 13, color: muted),
                )
              else ...[
                if (entry.group == PersonalInfoGroup.address) ...[
                  if (entry.recipient.isNotEmpty || entry.phone.isNotEmpty)
                    Text(
                      [entry.recipient, entry.phone]
                          .where((s) => s.isNotEmpty)
                          .join('  '),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  if (entry.detail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      entry.detail,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: scheme.onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ],
                if (entry.group == PersonalInfoGroup.custom &&
                    entry.detail.isNotEmpty)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.detail,
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '复制此项',
                        icon: Icon(
                          LucideIcons.copy,
                          size: 15,
                          color: muted,
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => onCopyField(entry.detail, entry.title),
                      ),
                    ],
                  ),
                if (entry.group == PersonalInfoGroup.custom &&
                    entry.specs.isNotEmpty) ...[
                  if (entry.detail.isNotEmpty) const SizedBox(height: 6),
                  for (final spec in entry.specs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          if (spec.label.isNotEmpty && spec.value.isNotEmpty) ...[
                            Flexible(
                              flex: 2,
                              child: Text(
                                spec.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: Text(
                                spec.value,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                          ] else
                            Expanded(
                              child: Text(
                                spec.value.isNotEmpty ? spec.value : spec.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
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
                            onPressed: () => onCopyField(
                              spec.value.isNotEmpty ? spec.value : spec.label,
                              spec.label.isNotEmpty ? spec.label : entry.title,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                if (entry.group == PersonalInfoGroup.size &&
                    entry.specs.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final spec in entry.specs)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest
                                .withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: RichText(
                            text: TextSpan(
                              style: TextStyle(
                                fontSize: 12.5,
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
                if (entry.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    entry.note,
                    style: TextStyle(fontSize: 12, color: muted),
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
