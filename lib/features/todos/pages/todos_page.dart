import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/entrance.dart';
import 'package:streak/core/widgets/glass.dart';
import 'package:streak/core/widgets/morph_menu.dart';
import 'package:streak/core/widgets/section_label.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/items/widgets/item_sheet.dart';
import 'package:streak/features/todos/data/markdown_todo_parser.dart';
import 'package:streak/features/todos/state/markdown_todos_controller.dart';

Future<void> showQuickMarkdownTodoSheet(BuildContext context) async {
  final todos = context.read<MarkdownTodosController>();
  if (!todos.isBound) {
    final bound = await todos.bindFile();
    if (!bound || !context.mounted) return;
  }
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => const _QuickMarkdownTodoSheet(),
  );
}

class _QuickMarkdownTodoSheet extends StatefulWidget {
  const _QuickMarkdownTodoSheet();

  @override
  State<_QuickMarkdownTodoSheet> createState() =>
      _QuickMarkdownTodoSheetState();
}

class _QuickMarkdownTodoSheetState extends State<_QuickMarkdownTodoSheet> {
  final _ctrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _saving = true);
    final todos = context.read<MarkdownTodosController>();
    final ok = await todos.add(text);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      AppSnackbar.success(context, '已写入 ${todos.fileName}');
    } else {
      setState(() => _saving = false);
      AppSnackbar.error(context, todos.error ?? '写入待办失败');
    }
  }

  @override
  Widget build(BuildContext context) {
    final todos = context.watch<MarkdownTodosController>();
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              '新建待办',
              subtitle: '将直接追加到 ${todos.fileName}',
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              autofocus: true,
              enabled: !_saving,
              decoration: const InputDecoration(
                prefixIcon: Icon(LucideIcons.listTodo, size: 18),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _submit,
              icon: const Icon(LucideIcons.check, size: 18),
              label: const Text('添加到 Markdown'),
            ),
          ],
        ),
      ),
    );
  }
}

class TodosPage extends StatefulWidget {
  const TodosPage({super.key, this.openId, this.compose = false});

  final String? openId;
  final bool compose;

  @override
  State<TodosPage> createState() => _TodosPageState();
}

enum _NotesTab { todos, items }

class _TodosPageState extends State<TodosPage> {
  static const _ungroupedLabel = '未分组';
  final _quickCtrl = TextEditingController();
  _NotesTab _activeTab = _NotesTab.todos;
  ItemCategory? _itemFilter;
  final Set<String> _collapsedItemTags = {};

  @override
  void initState() {
    super.initState();
    if (widget.compose) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showQuickMarkdownTodoSheet(context);
      });
    }
  }

  @override
  void dispose() {
    _quickCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuick(MarkdownTodosController todos) async {
    final text = _quickCtrl.text.trim();
    if (text.isEmpty) return;
    _quickCtrl.clear();
    await todos.add(text);
  }

  Future<void> _editTodoDialog(
    MarkdownTodosController todos,
    MarkdownTodoItem item,
  ) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => _EditTodoDialog(initialText: item.text),
    );
    if (updated == null || !mounted) return;
    final trimmed = updated.trim();
    if (trimmed.isEmpty || trimmed == item.text) return;
    final ok = await todos.edit(item, trimmed);
    if (!mounted) return;
    if (ok) {
      AppSnackbar.success(context, '已修改待办');
    } else {
      AppSnackbar.error(context, todos.error ?? '修改待办失败');
    }
  }

  List<(String tag, List<TrackedItem> items)> _groupItemsByTag(
    List<TrackedItem> items,
  ) {
    final grouped = <String, List<TrackedItem>>{};
    for (final item in items) {
      final tag = item.tag.trim().isEmpty ? _ungroupedLabel : item.tag.trim();
      grouped.putIfAbsent(tag, () => []).add(item);
    }
    final keys = grouped.keys.toList()
      ..sort((a, b) {
        if (a == _ungroupedLabel) return 1;
        if (b == _ungroupedLabel) return -1;
        return a.compareTo(b);
      });
    return [for (final k in keys) (k, grouped[k]!)];
  }

  Future<void> _confirmDeleteItem(
    ItemsController controller,
    TrackedItem item,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '删除物品',
      message: '确定删除「${item.name}」并取消其到期提醒吗？',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) await controller.deleteItem(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final todos = context.watch<MarkdownTodosController>();
    final itemsCtrl = context.watch<ItemsController>();
    final activeItems = itemsCtrl.activeItems(category: _itemFilter);
    final scheme = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('随记'),
        actions: [
          if (_activeTab == _NotesTab.todos && todos.isBound)
            GlassIconButton(
              icon: LucideIcons.refreshCw,
              tooltip: '重新读取 Markdown',
              onTap: todos.reload,
            ),
          if (_activeTab == _NotesTab.todos && todos.isBound)
            const SizedBox(width: 8),
          if (_activeTab == _NotesTab.todos) ...[
            GlassIconButton(
              icon: LucideIcons.folderOpen,
              tooltip: todos.isBound ? '更换绑定的 Markdown 文件' : '绑定本地 Markdown 文件',
              onTap: () => todos.bindFile(),
            ),
            const SizedBox(width: 8),
          ],
          MorphMenu(
            icon: LucideIcons.plus,
            tooltip: '新增',
            style: MorphMenuStyle(
              closed: scheme.primary.withValues(alpha: dark ? 0.24 : 0.14),
              open: scheme.surfaceContainerHigh,
              edge: scheme.primary.withValues(alpha: 0.28),
              ink: scheme.onSurface,
              tile: scheme.primary.withValues(alpha: 0.14),
              barrier: Colors.black.withValues(alpha: dark ? 0.36 : 0.14),
              blur: 14,
            ),
            items: [
              (
                icon: LucideIcons.listTodo,
                label: '新建待办',
                onTap: () => showQuickMarkdownTodoSheet(context),
              ),
              (
                icon: LucideIcons.pill,
                label: '新建药食',
                onTap: () => showItemSheet(
                  context,
                  initialCategory: ItemCategory.medicine,
                ),
              ),
              (
                icon: LucideIcons.laptop,
                label: '新建电子产品',
                onTap: () => showItemSheet(
                  context,
                  initialCategory: ItemCategory.electronics,
                ),
              ),
              (
                icon: LucideIcons.repeat,
                label: '新建耗材换新',
                onTap: () => showItemSheet(
                  context,
                  initialCategory: ItemCategory.consumable,
                ),
              ),
              (
                icon: LucideIcons.creditCard,
                label: '新建订阅服务',
                onTap: () => showItemSheet(
                  context,
                  initialCategory: ItemCategory.subscription,
                ),
              ),
              (
                icon: LucideIcons.idCard,
                label: '新建证件到期',
                onTap: () => showItemSheet(
                  context,
                  initialCategory: ItemCategory.document,
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: todos.reload,
        child: ListView(
          padding: context.pagePadding(16, 8, 16, 108),
          children: [
            Entrance(
              child: _NotesTabSwitcher(
                active: _activeTab,
                todoCount: todos.items.where((i) => !i.done).length,
                itemCount: itemsCtrl.activeItems().length,
                onChanged: (tab) => setState(() => _activeTab = tab),
              ),
            ),
            const SizedBox(height: 14),
            if (_activeTab == _NotesTab.todos) ...[
              Entrance(
                index: 1,
                child: Row(
                  children: [
                    Expanded(
                      child: SectionLabel(
                        todos.isBound
                            ? 'Markdown 待办 · ${todos.fileName}'
                            : 'Markdown 待办',
                      ),
                    ),
                    if (todos.isBound)
                      TextButton(
                        onPressed: todos.unbind,
                        child: const Text('解绑'),
                      ),
                  ],
                ),
              ),
              Entrance(
                index: 2,
                child: _MarkdownTodosSection(
                  controller: todos,
                  quickCtrl: _quickCtrl,
                  onSubmitQuick: () => _submitQuick(todos),
                  onEditItem: (item) => _editTodoDialog(todos, item),
                ),
              ),
            ] else ...[
              Entrance(
                index: 1,
                child: Row(
                  children: [
                    const Expanded(child: SectionLabel('物品临期与周期提醒')),
                    TextButton.icon(
                      onPressed: () => showItemSheet(
                        context,
                        initialCategory: _itemFilter ?? ItemCategory.medicine,
                      ),
                      icon: const Icon(LucideIcons.plus, size: 16),
                      label: const Text('添加物品'),
                    ),
                  ],
                ),
              ),
              Entrance(
                index: 2,
                child: _ItemFilterChips(
                  selected: _itemFilter,
                  onSelected: (cat) => setState(() => _itemFilter = cat),
                ),
              ),
              if (_itemFilter == ItemCategory.subscription) ...[
                const SizedBox(height: 10),
                Entrance(
                  index: 2,
                  child: _SubscriptionSummaryBanner(
                    summary: itemsCtrl.subscriptionCostSummary(),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Entrance(
                index: 3,
                child: activeItems.isEmpty
                    ? Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Icon(
                                LucideIcons.packageCheck,
                                size: 30,
                                color: context.tokens.muted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '暂无在管物品，可记录药食、电子保修、耗材换新、订阅服务与证件到期',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: context.tokens.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (tag, groupItems)
                              in _groupItemsByTag(activeItems)) ...[
                            _ItemTagGroupHeader(
                              tag: tag,
                              count: groupItems.length,
                              collapsed: _collapsedItemTags
                                  .contains('${_itemFilter?.name ?? 'all'}:$tag'),
                              onToggle: () => setState(() {
                                final key = '${_itemFilter?.name ?? 'all'}:$tag';
                                if (!_collapsedItemTags.remove(key)) {
                                  _collapsedItemTags.add(key);
                                }
                              }),
                            ),
                            if (!_collapsedItemTags.contains(
                              '${_itemFilter?.name ?? 'all'}:$tag',
                            )) ...[
                              const SizedBox(height: 6),
                              Card(
                                margin: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < groupItems.length; i++) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 16,
                                          endIndent: 16,
                                          color: scheme.outlineVariant
                                              .withValues(alpha: 0.35),
                                        ),
                                      _TrackedItemTile(
                                        item: groupItems[i],
                                        onTap: () => showItemSheet(
                                          context,
                                          editing: groupItems[i],
                                        ),
                                        onRenew: groupItems[i].canRenew
                                            ? () async {
                                                final next = await itemsCtrl
                                                    .renewItem(groupItems[i].id);
                                                if (next != null &&
                                                    context.mounted) {
                                                  final verb = next.category ==
                                                          ItemCategory.consumable
                                                      ? '已记录更换'
                                                      : '已记录续费';
                                                  AppSnackbar.success(
                                                    context,
                                                    '$verb「${next.name}」，下次到期 ${DateFormat('yyyy-MM-dd').format(next.expiryDate)}',
                                                  );
                                                }
                                              }
                                            : null,
                                        onArchive: () async {
                                          await itemsCtrl
                                              .archiveItem(groupItems[i].id);
                                          if (context.mounted) {
                                            AppSnackbar.info(
                                              context,
                                              '已归档「${groupItems[i].name}」并取消提醒',
                                            );
                                          }
                                        },
                                        onDelete: () => _confirmDeleteItem(
                                          itemsCtrl,
                                          groupItems[i],
                                        ),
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
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditTodoDialog extends StatefulWidget {
  const _EditTodoDialog({required this.initialText});

  final String initialText;

  @override
  State<_EditTodoDialog> createState() => _EditTodoDialogState();
}

class _EditTodoDialogState extends State<_EditTodoDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('修改待办'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        minLines: 1,
        maxLines: 2,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: const Text('保存'),
        ),
      ],
    );
  }
}

class _NotesTabSwitcher extends StatelessWidget {
  const _NotesTabSwitcher({
    required this.active,
    required this.todoCount,
    required this.itemCount,
    required this.onChanged,
  });

  final _NotesTab active;
  final int todoCount;
  final int itemCount;
  final ValueChanged<_NotesTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;

    Widget buildTab(_NotesTab tab, IconData icon, String label, int count) {
      final selected = active == tab;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(tab),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? scheme.onPrimary : muted,
                ),
                const SizedBox(width: 6),
                Text(
                  count > 0 ? '$label ($count)' : label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? scheme.onPrimary : muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          buildTab(_NotesTab.todos, LucideIcons.listTodo, '待办', todoCount),
          const SizedBox(width: 4),
          buildTab(_NotesTab.items, LucideIcons.package, '物品', itemCount),
        ],
      ),
    );
  }
}

class _MarkdownTodosSection extends StatelessWidget {
  const _MarkdownTodosSection({
    required this.controller,
    required this.quickCtrl,
    required this.onSubmitQuick,
    required this.onEditItem,
  });

  final MarkdownTodosController controller;
  final TextEditingController quickCtrl;
  final VoidCallback onSubmitQuick;
  final ValueChanged<MarkdownTodoItem> onEditItem;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;

    if (!controller.isBound) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(LucideIcons.fileText, size: 32, color: scheme.primary),
              const SizedBox(height: 10),
              Text(
                '绑定本地 Markdown 待办文件',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '在随记页勾选、新增或删除待办将实时双向写回原 .md 文件',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: context.tokens.muted),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => controller.bindFile(),
                    icon: const Icon(LucideIcons.folderOpen, size: 16),
                    label: const Text('选择本地 .md 文件'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => controller.bindFile(createNew: true),
                    icon: const Icon(LucideIcons.filePlus2, size: 16),
                    label: const Text('新建 .md 文件'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (controller.writePermissionWarning != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.triangleAlert,
                      size: 16,
                      color: Color(0xFFF59E0B),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        controller.writePermissionWarning!,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(LucideIcons.x, size: 15),
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.clearWritePermissionWarning,
                    ),
                  ],
                ),
              ),
            if (controller.error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  controller.error!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.tokens.danger,
                  ),
                ),
              ),
            if (controller.loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (controller.items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  '当前文件暂无 - [ ] 待办项，在下方输入即可添加',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: context.tokens.muted),
                ),
              )
            else
              for (final item in controller.items)
                _MarkdownTodoRow(
                  item: item,
                  onToggle: () => controller.toggle(item),
                  onEdit: () => onEditItem(item),
                  onDelete: () => controller.delete(item),
                ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: quickCtrl,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                    ),
                    onSubmitted: (_) => onSubmitQuick(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: '添加待办',
                  onPressed: onSubmitQuick,
                  icon: const Icon(LucideIcons.plus, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MarkdownTodoRow extends StatelessWidget {
  const _MarkdownTodoRow({
    required this.item,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final MarkdownTodoItem item;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          Checkbox(
            value: item.done,
            onChanged: (_) => onToggle(),
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onEdit,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: DefaultTextStyle.of(context).style.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        decoration:
                            item.done ? TextDecoration.lineThrough : null,
                        color: item.done
                            ? context.tokens.muted
                            : scheme.onSurface,
                      ),
                  child: Text(item.text),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '删除待办',
            icon: Icon(
              LucideIcons.trash2,
              size: 16,
              color: context.tokens.muted,
            ),
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _ItemTagGroupHeader extends StatelessWidget {
  const _ItemTagGroupHeader({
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

class _ItemFilterChips extends StatelessWidget {
  const _ItemFilterChips({
    required this.selected,
    required this.onSelected,
  });

  final ItemCategory? selected;
  final ValueChanged<ItemCategory?> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = <(ItemCategory?, String)>[
      (null, '全部'),
      for (final cat in ItemCategory.values) (cat, cat.label),
    ];
    final scheme = context.colors;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final (value, label) in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onSelected(value),
                child: AnimatedScale(
                  scale: selected == value ? 1 : 0.95,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected == value
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected == value
                            ? scheme.onPrimary
                            : context.tokens.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SubscriptionSummaryBanner extends StatelessWidget {
  const _SubscriptionSummaryBanner({required this.summary});

  final SubscriptionCostSummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    Widget metric(String label, String value, {Color? color}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: muted)),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: color ?? scheme.onSurface,
                ),
              ),
            ],
          ),
        );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            metric(
              '折合月均',
              '¥${summary.monthlyEquivalentCny.toStringAsFixed(1)}',
              color: scheme.primary,
            ),
            metric(
              '年化固定',
              '¥${summary.annualFixedCny.toStringAsFixed(0)}',
            ),
            metric(
              '30天待扣',
              '¥${summary.upcoming30DaysCny.toStringAsFixed(0)}',
              color: summary.upcoming30DaysCny > 0
                  ? context.tokens.warning
                  : null,
            ),
            if (summary.oneTimeThisYearCny > 0)
              metric(
                '本年一次',
                '¥${summary.oneTimeThisYearCny.toStringAsFixed(0)}',
              ),
          ],
        ),
      ),
    );
  }
}

class _TrackedItemTile extends StatelessWidget {
  const _TrackedItemTile({
    required this.item,
    required this.onTap,
    this.onRenew,
    required this.onArchive,
    required this.onDelete,
  });

  final TrackedItem item;
  final VoidCallback onTap;
  final VoidCallback? onRenew;
  final VoidCallback onArchive;
  final VoidCallback onDelete;

  IconData get _icon => switch (item.category) {
        ItemCategory.medicine => LucideIcons.pill,
        ItemCategory.electronics => LucideIcons.laptop,
        ItemCategory.consumable => LucideIcons.repeat,
        ItemCategory.subscription => LucideIcons.creditCard,
        ItemCategory.document => LucideIcons.idCard,
      };

  @override
  Widget build(BuildContext context) {
    final now = AppClock.today();
    final urgency = item.urgency(now);
    final days = item.daysRemaining(now);
    final statusColor = switch (urgency) {
      ItemUrgency.expired => context.tokens.danger,
      ItemUrgency.expiringSoon => context.tokens.warning,
      ItemUrgency.safe => context.tokens.success,
    };
    final badgeText = switch (urgency) {
      ItemUrgency.expired => '已过期 ${-days} 天',
      ItemUrgency.expiringSoon => days == 0 ? '今日到期' : '剩 $days 天',
      ItemUrgency.safe => '剩 $days 天',
    };
    final effStr = DateFormat('yyyy-MM-dd').format(item.effectiveExpiryDate);
    final cny = item.effectivePriceCny;
    final priceMeta = cny != null
        ? (item.currency != 'CNY' && item.price != null
            ? '${CurrencyPreset.of(item.currency).symbol}${item.price!.toStringAsFixed(item.price! == item.price!.roundToDouble() ? 0 : 2)} (≈¥${cny.toStringAsFixed(1)})'
            : '¥${cny.toStringAsFixed(cny == cny.roundToDouble() ? 0 : 1)}')
        : null;
    final metaParts = <String>[
      item.category.shortLabel,
      if (item.category == ItemCategory.subscription) item.billingMode.label,
      if (priceMeta != null) priceMeta,
      if (item.category == ItemCategory.subscription && item.autoRenew) '自动续费',
      if (item.category == ItemCategory.consumable && item.cycleDays != null)
        '每 ${item.cycleDays} 天',
      '到期 $effStr',
      if ((item.category == ItemCategory.medicine ||
              item.category == ItemCategory.document) &&
          item.storageLocation.isNotEmpty)
        item.storageLocation,
      if (item.category == ItemCategory.electronics && item.channel.isNotEmpty)
        item.channel,
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Icon + full item name (priority space, up to 2 lines) + compact countdown badge
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(_icon, color: statusColor, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Row 2: Compact metadata on left, renew action & overflow menu on right
            Row(
              children: [
                const SizedBox(width: 46),
                Expanded(
                  child: Text(
                    metaParts.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.tokens.muted,
                      height: 1.35,
                    ),
                  ),
                ),
                if (onRenew != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: onRenew,
                    child: Text(
                      item.category == ItemCategory.consumable ? '已更换' : '已续费',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    LucideIcons.ellipsisVertical,
                    size: 17,
                    color: context.tokens.muted,
                  ),
                  onSelected: (value) {
                    switch (value) {
                      case 'renew':
                        onRenew?.call();
                      case 'edit':
                        onTap();
                      case 'archive':
                        onArchive();
                      case 'delete':
                        onDelete();
                    }
                  },
                  itemBuilder: (_) => [
                    if (onRenew != null)
                      PopupMenuItem(
                        value: 'renew',
                        child: Text(
                          item.category == ItemCategory.consumable
                              ? '已更换（顺延下期）'
                              : '已续费（顺延下期）',
                        ),
                      ),
                    const PopupMenuItem(value: 'edit', child: Text('编辑')),
                    const PopupMenuItem(value: 'archive', child: Text('归档')),
                    const PopupMenuItem(value: 'delete', child: Text('删除')),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
