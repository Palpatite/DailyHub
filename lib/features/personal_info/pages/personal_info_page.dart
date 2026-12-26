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
  PersonalInfoGroup? _filter;
  final Set<String> _revealedIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searching = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matchesQuery(PersonalInfoEntry e, String q) {
    if (q.isEmpty) return true;
    final lower = q.toLowerCase();
    if (e.title.toLowerCase().contains(lower)) return true;
    if (e.subTag.toLowerCase().contains(lower)) return true;
    if (e.recipient.toLowerCase().contains(lower)) return true;
    if (e.phone.toLowerCase().contains(lower)) return true;
    if (e.detail.toLowerCase().contains(lower)) return true;
    if (e.note.toLowerCase().contains(lower)) return true;
    for (final s in e.specs) {
      if (s.label.toLowerCase().contains(lower) ||
          s.value.toLowerCase().contains(lower)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _copy(PersonalInfoEntry entry) async {
    final text = entry.copyText;
    if (text.isEmpty) {
      AppSnackbar.warning(context, '该条目暂无可复制内容');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppSnackbar.success(context, '已复制「${entry.title}」');
  }

  Future<void> _confirmDelete(
    PersonalInfoController ctrl,
    PersonalInfoEntry entry,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '删除常用信息',
      message: '确定删除「${entry.title}」吗？',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) await ctrl.deleteEntry(entry.id);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<PersonalInfoController>();
    final baseItems =
        _filter == null ? ctrl.entries : ctrl.entriesByGroup(_filter!);
    final items = baseItems
        .where((e) => _matchesQuery(e, _query))
        .toList(growable: false);
    final scheme = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('档案'),
        actions: [
          GlassIconButton(
            icon: _searching ? LucideIcons.x : LucideIcons.search,
            tooltip: _searching ? '关闭搜索' : '搜索档案',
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
              initialGroup: _filter ?? PersonalInfoGroup.address,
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
                labelText: '搜索档案',
                prefixIcon: const Icon(LucideIcons.search, size: 17),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
            const SizedBox(height: 12),
          ],
          Entrance(
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final (value, label) in <(PersonalInfoGroup?, String)>[
                    (null, '全部'),
                    for (final g in PersonalInfoGroup.values) (g, g.label),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _filter = value),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _filter == value
                                ? scheme.primary
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: _filter == value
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
                        _query.isNotEmpty ? '未找到匹配的档案' : '暂无个人常用信息',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '可收纳快递地址、自由规格尺码档案（衣服/鞋子/裤子）与常用速查卡，一键复制并随 S3 同步',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: context.tokens.muted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => showPersonalInfoSheet(
                          context,
                          initialGroup: _filter ?? PersonalInfoGroup.address,
                        ),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('立即添加'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              Entrance(
                index: i + 1,
                child: _PersonalInfoCard(
                  entry: items[i],
                  revealed: !items[i].sensitive ||
                      _revealedIds.contains(items[i].id),
                  onToggleReveal: items[i].sensitive
                      ? () => setState(() {
                            if (!_revealedIds.remove(items[i].id)) {
                              _revealedIds.add(items[i].id);
                            }
                          })
                      : null,
                  onCopy: () => _copy(items[i]),
                  onEdit: () =>
                      showPersonalInfoSheet(context, editing: items[i]),
                  onDelete: () => _confirmDelete(ctrl, items[i]),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _PersonalInfoCard extends StatelessWidget {
  const _PersonalInfoCard({
    required this.entry,
    required this.revealed,
    required this.onToggleReveal,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
  });

  final PersonalInfoEntry entry;
  final bool revealed;
  final VoidCallback? onToggleReveal;
  final VoidCallback onCopy;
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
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
                            entry.group == PersonalInfoGroup.size &&
                                    entry.subTag.isNotEmpty
                                ? entry.subTag
                                : entry.group.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                        ),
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
                    tooltip: '一键复制',
                    icon: Icon(
                      LucideIcons.copy,
                      size: 17,
                      color: scheme.primary,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: onCopy,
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
                  '••••••••••••（点击眼睛查看，或直接点击右上角复制）',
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
                  Text(
                    entry.detail,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: scheme.onSurface,
                    ),
                  ),
                if (entry.specs.isNotEmpty) ...[
                  if (entry.group == PersonalInfoGroup.custom &&
                      entry.detail.isNotEmpty)
                    const SizedBox(height: 8),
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
                ],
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
