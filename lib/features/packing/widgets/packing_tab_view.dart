import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/packing/data/packing_list.dart';
import 'package:streak/features/packing/state/packing_lists_controller.dart';
import 'package:uuid/uuid.dart';

const _kDefaultPackingGroups = ['证件', '电子', '衣物', '洗漱', '药品', '其他'];

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
    this.initialValue = '',
  });

  final String title;
  final String label;
  final String confirmLabel;
  final String initialValue;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.label,
          isDense: true,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

Future<PackingList?> showCreatePackingListDialog(
  BuildContext context, {
  String? initialTitle,
  String dialogTitle = '新建出行清单',
  String confirmLabel = '创建',
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _TextInputDialog(
      title: dialogTitle,
      label: '清单名称',
      confirmLabel: confirmLabel,
      initialValue: initialTitle ?? '',
    ),
  );
  if (result == null || result.trim().isEmpty || !context.mounted) {
    return null;
  }
  final packing = Provider.of<PackingListsController?>(context, listen: false);
  if (packing == null) return null;
  return packing.createList(result.trim());
}

class PackingTabView extends StatefulWidget {
  const PackingTabView({super.key});

  @override
  State<PackingTabView> createState() => _PackingTabViewState();
}

class _PackingTabViewState extends State<PackingTabView> {
  static const _ungroupedLabel = '未分组';
  String? _selectedListId;
  bool _hidePacked = false;
  final Set<String> _collapsedGroups = {};

  Future<void> _createNewList(
    PackingListsController ctrl, {
    bool withStarterTemplate = false,
  }) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: '新建出行清单',
        label: '清单名称',
        confirmLabel: '创建',
        initialValue: withStarterTemplate ? '短途出行' : '',
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    const uuid = Uuid();
    final starter = withStarterTemplate
        ? <PackingItem>[
            PackingItem(id: uuid.v4(), name: '身份证', group: '证件'),
            PackingItem(id: uuid.v4(), name: '充电器与数据线', group: '电子'),
            PackingItem(id: uuid.v4(), name: '充电宝', group: '电子'),
            PackingItem(id: uuid.v4(), name: '换洗衣物', group: '衣物'),
            PackingItem(id: uuid.v4(), name: '洗漱用品', group: '洗漱'),
            PackingItem(id: uuid.v4(), name: '常用药', group: '药品'),
          ]
        : const <PackingItem>[];
    final created = await ctrl.createList(name.trim(), items: starter);
    if (!mounted) return;
    setState(() => _selectedListId = created.id);
    AppSnackbar.success(context, '已创建「${created.title}」');
  }

  Future<void> _showListActions(
    PackingListsController ctrl,
    PackingList list,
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
                  list.title,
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
              leading: const Icon(LucideIcons.rotateCcw, size: 19),
              title: const Text('一键重置勾选（下次复用）'),
              onTap: () => Navigator.of(sheetCtx).pop('reset'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.copy, size: 19),
              title: const Text('复制为新清单'),
              onTap: () => Navigator.of(sheetCtx).pop('duplicate'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.pencil, size: 19),
              title: const Text('重命名'),
              onTap: () => Navigator.of(sheetCtx).pop('rename'),
            ),
            ListTile(
              leading: Icon(
                LucideIcons.trash2,
                size: 19,
                color: sheetCtx.colors.error,
              ),
              title: Text(
                '删除清单',
                style: TextStyle(color: sheetCtx.colors.error),
              ),
              onTap: () => Navigator.of(sheetCtx).pop('delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'reset':
        await _confirmReset(ctrl, list);
      case 'duplicate':
        final copy = await ctrl.duplicateList(list.id);
        if (copy != null && mounted) {
          setState(() => _selectedListId = copy.id);
          AppSnackbar.success(context, '已复制「${copy.title}」');
        }
      case 'rename':
        await _renameList(ctrl, list);
      case 'delete':
        final ok = await showAppConfirmDialog(
          context,
          title: '删除清单',
          message: '确定删除「${list.title}」吗？',
          confirmLabel: '删除',
          icon: LucideIcons.trash2,
        );
        if (ok == true && mounted) {
          await ctrl.deleteList(list.id);
          if (_selectedListId == list.id) {
            setState(() => _selectedListId = null);
          }
        }
    }
  }

  Future<void> _renameList(
    PackingListsController ctrl,
    PackingList list,
  ) async {
    final next = await showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: '重命名清单',
        label: '清单名称',
        confirmLabel: '保存',
        initialValue: list.title,
      ),
    );
    if (next == null || next.trim().isEmpty || !mounted) return;
    await ctrl.renameList(list.id, next.trim());
  }

  Future<void> _confirmReset(
    PackingListsController ctrl,
    PackingList list,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '重置勾选',
      message: '将「${list.title}」中的所有物品恢复为未装包状态？',
      confirmLabel: '重置',
      icon: LucideIcons.rotateCcw,
    );
    if (ok == true && mounted) {
      await ctrl.resetChecks(list.id);
      if (mounted) AppSnackbar.success(context, '已重置「${list.title}」');
    }
  }

  Future<void> _showItemEditor(
    PackingListsController ctrl,
    PackingList list, {
    PackingItem? editing,
  }) async {
    final existingGroups = list.items
        .map((i) => i.group.trim())
        .where((g) => g.isNotEmpty)
        .toSet();
    final suggestedGroups = {...existingGroups, ..._kDefaultPackingGroups};
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PackingItemSheet(
        listId: list.id,
        editing: editing,
        suggestedGroups: suggestedGroups.toList(growable: false),
      ),
    );
  }

  Future<void> _showItemActions(
    PackingListsController ctrl,
    PackingList list,
    PackingItem item,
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
                  item.name,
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
                color: sheetCtx.colors.error,
              ),
              title: Text(
                '删除',
                style: TextStyle(color: sheetCtx.colors.error),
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
      await _showItemEditor(ctrl, list, editing: item);
    } else if (action == 'delete') {
      await ctrl.removeItem(list.id, item.id);
    }
  }

  List<(String group, List<PackingItem> items)> _groupItems(
    List<PackingItem> items,
  ) {
    final grouped = <String, List<PackingItem>>{};
    for (final item in items) {
      if (_hidePacked && item.packed) continue;
      final key = item.group.trim().isEmpty ? _ungroupedLabel : item.group.trim();
      grouped.putIfAbsent(key, () => []).add(item);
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
    final ctrl = Provider.of<PackingListsController?>(context);
    if (ctrl == null) return const SizedBox.shrink();

    final lists = ctrl.lists;
    final scheme = context.colors;
    final muted = context.tokens.muted;

    if (lists.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(LucideIcons.luggage, size: 32, color: scheme.primary),
              const SizedBox(height: 10),
              Text(
                '暂无出行清单',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        _createNewList(ctrl, withStarterTemplate: true),
                    icon: const Icon(LucideIcons.sparkles, size: 16),
                    label: const Text('从基础模板创建'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _createNewList(ctrl),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text('新建空白清单'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final current = lists.firstWhere(
      (l) => l.id == _selectedListId,
      orElse: () => lists.first,
    );
    final grouped = _groupItems(current.items);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // List switcher strip
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final list in lists)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedListId = list.id),
                    onLongPress: () => _showListActions(ctrl, list),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: list.id == current.id
                            ? scheme.primary
                            : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            list.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: list.id == current.id
                                  ? scheme.onPrimary
                                  : scheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${list.packedCount}/${list.totalCount}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: list.id == current.id
                                  ? scheme.onPrimary.withValues(alpha: 0.85)
                                  : muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              GestureDetector(
                onTap: () => _createNewList(ctrl),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(LucideIcons.plus, size: 16, color: muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Current list summary & quick actions card
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onLongPress: () => _showListActions(ctrl, current),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                current.title,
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
                            Flexible(
                              flex: 0,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (current.isAllPacked
                                          ? context.tokens.success
                                          : scheme.primary)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  current.isAllPacked
                                      ? '已齐'
                                      : '${current.packedCount}/${current.totalCount}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: current.isAllPacked
                                        ? context.tokens.success
                                        : scheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _hidePacked ? '显示已装包' : '隐藏已装包',
                      icon: Icon(
                        _hidePacked ? LucideIcons.eye : LucideIcons.eyeOff,
                        size: 17,
                        color: _hidePacked ? scheme.primary : muted,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          setState(() => _hidePacked = !_hidePacked),
                    ),
                    IconButton(
                      tooltip: '重置勾选',
                      icon: Icon(
                        LucideIcons.rotateCcw,
                        size: 17,
                        color: muted,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: current.packedCount > 0
                          ? () => _confirmReset(ctrl, current)
                          : null,
                    ),
                    IconButton(
                      tooltip: '添加物品',
                      icon: Icon(
                        LucideIcons.plus,
                        size: 18,
                        color: scheme.primary,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _showItemEditor(ctrl, current),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: current.progress,
                    minHeight: 6,
                    backgroundColor:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.8),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      current.isAllPacked
                          ? context.tokens.success
                          : scheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        if (current.items.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    '还没有待带物品',
                    style: TextStyle(fontSize: 13.5, color: muted),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: () => _showItemEditor(ctrl, current),
                    icon: const Icon(LucideIcons.plus, size: 16),
                    label: const Text('添加物品'),
                  ),
                ],
              ),
            ),
          )
        else if (grouped.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                '全部物品都已装包',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: context.tokens.success,
                ),
              ),
            ),
          )
        else
          for (final (group, groupItems) in grouped) ...[
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() {
                final key = '${current.id}:$group';
                if (!_collapsedGroups.remove(key)) {
                  _collapsedGroups.add(key);
                }
              }),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                child: Row(
                  children: [
                    Icon(
                      _collapsedGroups.contains('${current.id}:$group')
                          ? LucideIcons.chevronRight
                          : LucideIcons.chevronDown,
                      size: 18,
                      color: muted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        group,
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${groupItems.where((i) => i.packed).length}/${groupItems.length}',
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
            ),
            if (!_collapsedGroups.contains('${current.id}:$group')) ...[
              const SizedBox(height: 6),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < groupItems.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: 14,
                          endIndent: 14,
                          color: scheme.outlineVariant.withValues(alpha: 0.35),
                        ),
                      _PackingItemRow(
                        item: groupItems[i],
                        onToggle: () =>
                            ctrl.toggleItem(current.id, groupItems[i].id),
                        onLongPress: () =>
                            _showItemActions(ctrl, current, groupItems[i]),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ] else
              const SizedBox(height: 6),
          ],
      ],
    );
  }
}

class _PackingItemRow extends StatelessWidget {
  const _PackingItemRow({
    required this.item,
    required this.onToggle,
    required this.onLongPress,
  });

  final PackingItem item;
  final VoidCallback onToggle;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onToggle,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        child: Row(
          children: [
            Checkbox(
              value: item.packed,
              onChanged: (_) => onToggle(),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration:
                          item.packed ? TextDecoration.lineThrough : null,
                      color: item.packed ? muted : scheme.onSurface,
                    ),
                  ),
                  if (item.note.isNotEmpty)
                    Text(
                      item.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                ],
              ),
            ),
            if (item.quantity > 1) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '×${item.quantity}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PackingItemSheet extends StatefulWidget {
  const _PackingItemSheet({
    required this.listId,
    this.editing,
    required this.suggestedGroups,
  });

  final String listId;
  final PackingItem? editing;
  final List<String> suggestedGroups;

  @override
  State<_PackingItemSheet> createState() => _PackingItemSheetState();
}

class _PackingItemSheetState extends State<_PackingItemSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _groupCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _noteCtrl;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _groupCtrl = TextEditingController(text: e?.group ?? '');
    _qtyCtrl = TextEditingController(text: '${e?.quantity ?? 1}');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _groupCtrl.dispose();
    _qtyCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '请输入物品名称');
      return;
    }
    final qty = (int.tryParse(_qtyCtrl.text.trim()) ?? 1).clamp(1, 999);
    final ctrl = context.read<PackingListsController>();
    final editing = widget.editing;
    if (editing == null) {
      await ctrl.addItem(
        widget.listId,
        name: name,
        group: _groupCtrl.text,
        quantity: qty,
        note: _noteCtrl.text,
      );
    } else {
      await ctrl.updateItem(
        widget.listId,
        editing.copyWith(
          name: name,
          group: _groupCtrl.text,
          quantity: qty,
          note: _noteCtrl.text,
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(widget.editing == null ? '添加出行物品' : '编辑出行物品'),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    autofocus: widget.editing == null,
                    decoration: InputDecoration(
                      labelText: '物品名称',
                      errorText: _nameError,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 82,
                  child: TextField(
                    controller: _qtyCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: '数量',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final g in widget.suggestedGroups)
                  ChoiceChip(
                    label: Text(g, style: const TextStyle(fontSize: 12)),
                    selected: _groupCtrl.text.trim() == g,
                    onSelected: (sel) =>
                        setState(() => _groupCtrl.text = sel ? g : ''),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _groupCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: '分组标签（可选）',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: '备注（可选）',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(widget.editing == null ? '添加到清单' : '保存修改'),
            ),
          ],
        ),
      ),
    );
  }
}
