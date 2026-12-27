import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/utils/biometric_guard.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/entrance.dart';
import 'package:streak/core/widgets/glass.dart';
import 'package:streak/core/widgets/morph_menu.dart';
import 'package:streak/core/widgets/section_label.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/habits/data/category.dart';
import 'package:streak/features/items/data/item_group_category.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/items/widgets/item_archive_sheet.dart';
import 'package:streak/features/items/widgets/item_group_category_sheet.dart';
import 'package:streak/features/items/widgets/item_icon_picker.dart';
import 'package:streak/features/items/widgets/item_sheet.dart';
import 'package:streak/features/packing/state/packing_lists_controller.dart';
import 'package:streak/features/packing/widgets/packing_tab_view.dart';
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

enum _NotesTab { todos, items, packing }

class _TodosPageState extends State<TodosPage> {
  static const _ungroupedLabel = '未分组';
  _NotesTab _activeTab = _NotesTab.todos;
  ItemCategory _itemFilter = ItemCategory.medicine;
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

  Future<void> _archiveItemFlow(
    ItemsController controller,
    TrackedItem item,
  ) async {
    final days = await showArchiveItemDialog(
      context,
      itemName: item.name,
      defaultDays: controller.defaultArchiveRetentionDays,
    );
    if (days == null || !mounted) return;
    await controller.archiveItem(item.id, retentionDays: days);
    if (!mounted) return;
    AppSnackbar.info(context, '已归档「${item.name}」，保留 $days 天');
  }

  Future<void> _openItemEditor(TrackedItem item) async {
    if (item.hasDocumentNumber) {
      final ok = await BiometricGuard.verify('验证指纹以查看或修改证件信息');
      if (!ok || !mounted) return;
    }
    await showItemSheet(context, editing: item, biometricVerified: true);
  }

  Future<void> _copyDocumentNumber(TrackedItem item) async {
    if (!item.hasDocumentNumber) return;
    final ok = await BiometricGuard.verify('验证指纹以复制证件号码');
    if (!ok || !mounted) return;
    await Clipboard.setData(ClipboardData(text: item.documentNumber.trim()));
    if (!mounted) return;
    AppSnackbar.success(context, '已复制「${item.name}」号码');
  }

  Future<void> _viewDocumentNumber(TrackedItem item) async {
    if (!item.hasDocumentNumber) return;
    final ok = await BiometricGuard.verify('验证指纹以查看证件号码');
    if (!ok || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(item.name),
        content: SelectableText(
          item.documentNumber.trim(),
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('关闭'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: item.documentNumber.trim()),
              );
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              if (mounted) AppSnackbar.success(context, '已复制证件号码');
            },
            icon: const Icon(LucideIcons.copy, size: 15),
            label: const Text('复制'),
          ),
        ],
      ),
    );
  }

  Future<void> _showItemActionSheet(
    ItemsController itemsCtrl,
    TrackedItem item,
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
            if (item.canRenew)
              ListTile(
                leading: const Icon(LucideIcons.refreshCw, size: 19),
                title: Text(
                  item.category == ItemCategory.consumable
                      ? '已更换（顺延下期）'
                      : '已续费（顺延下期）',
                ),
                onTap: () => Navigator.of(sheetCtx).pop('renew'),
              ),
            ListTile(
              leading: const Icon(LucideIcons.pencil, size: 19),
              title: const Text('编辑'),
              onTap: () => Navigator.of(sheetCtx).pop('edit'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.archive, size: 19),
              title: const Text('归档'),
              onTap: () => Navigator.of(sheetCtx).pop('archive'),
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
    switch (action) {
      case 'renew':
        final next = await itemsCtrl.renewItem(item.id);
        if (next != null && mounted) {
          final verb =
              next.category == ItemCategory.consumable ? '已记录更换' : '已记录续费';
          AppSnackbar.success(
            context,
            '$verb「${next.name}」，下次到期 ${DateFormat('yyyy-MM-dd').format(next.expiryDate)}',
          );
        }
      case 'edit':
        await _openItemEditor(item);
      case 'archive':
        await _archiveItemFlow(itemsCtrl, item);
      case 'delete':
        await _confirmDeleteItem(itemsCtrl, item);
    }
  }

  Future<void> _showGridLayoutSheet(ItemsController itemsCtrl) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final current = itemsCtrl.gridColumns;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetTitle('分类卡片排布'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cols in const [1, 2, 3, 4, 5])
                      ChoiceChip(
                        label: Text(
                          '$cols 列（${(ItemCategory.values.length / cols).ceil()} 行）',
                        ),
                        selected: current == cols,
                        onSelected: (_) async {
                          await itemsCtrl.setGridColumns(cols);
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final todos = context.watch<MarkdownTodosController>();
    final itemsCtrl = context.watch<ItemsController>();
    final packingCtrl = Provider.of<PackingListsController?>(context);
    final activeItems = itemsCtrl.activeItems(category: _itemFilter);
    final archivedCount = itemsCtrl.archivedItems().length;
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
          if (_activeTab == _NotesTab.items) ...[
            GlassIconButton(
              icon: LucideIcons.layoutGrid,
              tooltip: '调整分类卡片行列',
              onTap: () => _showGridLayoutSheet(itemsCtrl),
            ),
            const SizedBox(width: 8),
            Stack(
              clipBehavior: Clip.none,
              children: [
                GlassIconButton(
                  icon: LucideIcons.archive,
                  tooltip: '已归档物品',
                  onTap: () => showArchivedItemsSheet(context),
                ),
                if (archivedCount > 0)
                  Positioned(
                    right: -2,
                    top: -2,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '$archivedCount',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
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
              if (packingCtrl != null)
                (
                  icon: LucideIcons.luggage,
                  label: '新建出行清单',
                  onTap: () async {
                    final created = await showCreatePackingListDialog(context);
                    if (created != null && mounted) {
                      setState(() => _activeTab = _NotesTab.packing);
                      AppSnackbar.success(context, '已创建「${created.title}」');
                    }
                  },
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
                packingCount: packingCtrl?.lists.length ?? 0,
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
                  onEditItem: (item) => _editTodoDialog(todos, item),
                ),
              ),
            ] else if (_activeTab == _NotesTab.packing) ...[
              const Entrance(
                index: 1,
                child: PackingTabView(),
              ),
            ] else ...[
              Entrance(
                index: 1,
                child: _ItemCategoryGrid(
                  selected: _itemFilter,
                  columns: itemsCtrl.gridColumns,
                  itemsCtrl: itemsCtrl,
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
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Icon(
                                defaultItemCategoryIcon(_itemFilter),
                                size: 28,
                                color: context.tokens.muted,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '暂无${_itemFilter.label}',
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
                            Builder(
                              builder: (context) {
                                final groupCat = tag == _ungroupedLabel
                                    ? null
                                    : itemsCtrl.groupCategoryByName(
                                        _itemFilter,
                                        tag,
                                      );
                                return _ItemTagGroupHeader(
                                  tag: tag,
                                  count: groupItems.length,
                                  category: groupCat,
                                  collapsed: _collapsedItemTags
                                      .contains('${_itemFilter.name}:$tag'),
                                  onToggle: () => setState(() {
                                    final key = '${_itemFilter.name}:$tag';
                                    if (!_collapsedItemTags.remove(key)) {
                                      _collapsedItemTags.add(key);
                                    }
                                  }),
                                  onLongPress: groupCat == null
                                      ? null
                                      : () async {
                                          final edited =
                                              await showItemGroupCategorySheet(
                                            context,
                                            scope: _itemFilter,
                                            initial: groupCat,
                                          );
                                          if (edited != null && mounted) {
                                            await itemsCtrl
                                                .upsertGroupCategory(edited);
                                          }
                                        },
                                );
                              },
                            ),
                            if (!_collapsedItemTags.contains(
                              '${_itemFilter.name}:$tag',
                            )) ...[
                              const SizedBox(height: 6),
                              Card(
                                margin: EdgeInsets.zero,
                                clipBehavior: Clip.antiAlias,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < groupItems.length; i++) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          indent: 14,
                                          endIndent: 14,
                                          color: scheme.outlineVariant
                                              .withValues(alpha: 0.35),
                                        ),
                                      _TrackedItemTile(
                                        item: groupItems[i],
                                        categoryColor: itemsCtrl
                                            .groupCategoryByName(
                                              groupItems[i].category,
                                              groupItems[i].tag,
                                            )
                                            ?.color,
                                        onTap: () =>
                                            _openItemEditor(groupItems[i]),
                                        onLongPress: () => _showItemActionSheet(
                                          itemsCtrl,
                                          groupItems[i],
                                        ),
                                        onViewDocNumber:
                                            groupItems[i].hasDocumentNumber
                                                ? () => _viewDocumentNumber(
                                                      groupItems[i],
                                                    )
                                                : null,
                                        onCopyDocNumber:
                                            groupItems[i].hasDocumentNumber
                                                ? () => _copyDocumentNumber(
                                                      groupItems[i],
                                                    )
                                                : null,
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
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: const Text('修改待办'),
      content: SizedBox(
        width: 440,
        child: TextField(
          controller: _ctrl,
          autofocus: true,
          keyboardType: TextInputType.multiline,
          minLines: 4,
          maxLines: 8,
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            contentPadding: const EdgeInsets.all(12),
          ),
        ),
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
    required this.packingCount,
    required this.onChanged,
  });

  final _NotesTab active;
  final int todoCount;
  final int itemCount;
  final int packingCount;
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
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              color: selected ? scheme.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? scheme.onPrimary : muted,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    count > 0 ? '$label ($count)' : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: selected ? scheme.onPrimary : muted,
                    ),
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
          const SizedBox(width: 4),
          buildTab(_NotesTab.packing, LucideIcons.luggage, '清单', packingCount),
        ],
      ),
    );
  }
}

class _MarkdownTodosSection extends StatelessWidget {
  const _MarkdownTodosSection({
    required this.controller,
    required this.onEditItem,
  });

  final MarkdownTodosController controller;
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
            else if (controller.items.isNotEmpty)
              for (final item in controller.items)
                _MarkdownTodoRow(
                  item: item,
                  onToggle: () => controller.toggle(item),
                  onEdit: () => onEditItem(item),
                  onDelete: () => controller.delete(item),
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
    this.category,
    required this.collapsed,
    required this.onToggle,
    this.onLongPress,
  });

  final String tag;
  final int count;
  final ItemGroupCategory? category;
  final bool collapsed;
  final VoidCallback onToggle;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final cat = category;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      onLongPress: onLongPress,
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
            if (cat != null) ...[
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Icon(
                  CategoryIcons.resolve(cat.icon),
                  size: 13,
                  color: cat.color,
                ),
              ),
              const SizedBox(width: 7),
            ],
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

class _ItemCategoryGrid extends StatelessWidget {
  const _ItemCategoryGrid({
    required this.selected,
    required this.columns,
    required this.itemsCtrl,
    required this.onSelected,
  });

  final ItemCategory selected;
  final int columns;
  final ItemsController itemsCtrl;
  final ValueChanged<ItemCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final now = AppClock.today();
    final cats = ItemCategory.values;
    final cols = columns.clamp(1, 5);
    final compact = cols >= 3;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cats.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: cols == 1 ? 48 : (compact ? 64 : 54),
      ),
      itemBuilder: (context, index) {
        final cat = cats[index];
        final active = selected == cat;
        final catItems = itemsCtrl.activeItems(category: cat, now: now);
        final hasUrgent = catItems.any(
          (i) => i.urgency(now) != ItemUrgency.safe,
        );
        final hasExpired = catItems.any(
          (i) => i.urgency(now) == ItemUrgency.expired,
        );

        return Material(
          color: active
              ? scheme.primary
              : scheme.surfaceContainerHighest.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelected(cat),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 6 : 10,
                vertical: compact ? 6 : 8,
              ),
              child: compact
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              defaultItemCategoryIcon(cat),
                              size: 16,
                              color: active ? scheme.onPrimary : scheme.primary,
                            ),
                            if (catItems.isNotEmpty) ...[
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${catItems.length}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: active ? scheme.onPrimary : muted,
                                  ),
                                ),
                              ),
                            ],
                            if (hasUrgent && !active) ...[
                              const SizedBox(width: 3),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: hasExpired
                                      ? context.tokens.danger
                                      : context.tokens.warning,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          cols >= 4 ? cat.shortLabel : cat.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: active ? scheme.onPrimary : scheme.onSurface,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Icon(
                          defaultItemCategoryIcon(cat),
                          size: 17,
                          color: active ? scheme.onPrimary : scheme.primary,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            cat.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color:
                                  active ? scheme.onPrimary : scheme.onSurface,
                            ),
                          ),
                        ),
                        if (hasUrgent && !active)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(right: 4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasExpired
                                  ? context.tokens.danger
                                  : context.tokens.warning,
                            ),
                          ),
                        Text(
                          '${catItems.length}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: active
                                ? scheme.onPrimary.withValues(alpha: 0.9)
                                : muted,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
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
    final metrics = <(String label, String value, Color? color)>[
      (
        '折合月均',
        '¥${summary.monthlyEquivalentCny.toStringAsFixed(1)}',
        scheme.primary,
      ),
      (
        '年化固定',
        '¥${summary.annualFixedCny.toStringAsFixed(0)}',
        null,
      ),
      (
        '30天待扣',
        '¥${summary.upcoming30DaysCny.toStringAsFixed(0)}',
        summary.upcoming30DaysCny > 0 ? context.tokens.warning : null,
      ),
      if (summary.oneTimeThisYearCny > 0)
        (
          '本年一次',
          '¥${summary.oneTimeThisYearCny.toStringAsFixed(0)}',
          null,
        ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: IntrinsicHeight(
          child: Row(
            children: [
              for (var i = 0; i < metrics.length; i++) ...[
                if (i > 0)
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    indent: 4,
                    endIndent: 4,
                    color: scheme.outlineVariant.withValues(alpha: 0.45),
                  ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        metrics[i].$1,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          metrics[i].$2,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: metrics[i].$3 ?? scheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackedItemTile extends StatelessWidget {
  const _TrackedItemTile({
    required this.item,
    this.categoryColor,
    required this.onTap,
    required this.onLongPress,
    this.onViewDocNumber,
    this.onCopyDocNumber,
    this.onRenew,
  });

  final TrackedItem item;
  final Color? categoryColor;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onViewDocNumber;
  final VoidCallback? onCopyDocNumber;
  final VoidCallback? onRenew;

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
    final iconAccent = item.colorValue != null
        ? Color(item.colorValue!)
        : (categoryColor ?? statusColor);
    final hasCover = item.hasPhoto && File(item.photoPath).existsSync();
    final surface = context.colors.surface;
    final badgeText = '$days天';
    final effStr = DateFormat('yyyy-MM-dd').format(item.effectiveExpiryDate);
    final cny = item.effectivePriceCny;
    final priceMeta = cny != null
        ? (item.currency != 'CNY' && item.price != null
            ? '${CurrencyPreset.of(item.currency).symbol}${item.price!.toStringAsFixed(item.price! == item.price!.roundToDouble() ? 0 : 2)}'
            : '¥${cny.toStringAsFixed(cny == cny.roundToDouble() ? 0 : 1)}')
        : null;
    final metaParts = switch (item.category) {
      ItemCategory.subscription => <String>[
          item.billingMode.shortLabel,
          if (priceMeta != null) priceMeta,
          effStr,
        ],
      ItemCategory.consumable => <String>[
          if (item.cycleDays != null) '每${item.cycleDays}天',
          effStr,
        ],
      ItemCategory.medicine ||
      ItemCategory.electronics ||
      ItemCategory.document =>
        <String>[effStr],
    };

    final rowContent = Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ItemIconAvatar(
            item: item,
            color: iconAccent,
            size: 34,
            iconSize: 17,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  metaParts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.tokens.muted,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          if (onViewDocNumber != null)
            IconButton(
              tooltip: '指纹查看号码',
              icon: Icon(
                LucideIcons.eye,
                size: 16,
                color: context.tokens.muted,
              ),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              padding: EdgeInsets.zero,
              onPressed: onViewDocNumber,
            ),
          if (onCopyDocNumber != null)
            IconButton(
              tooltip: '指纹复制号码',
              icon: Icon(
                LucideIcons.copy,
                size: 16,
                color: context.colors.primary,
              ),
              style: IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
              padding: EdgeInsets.zero,
              onPressed: onCopyDocNumber,
            ),
          if (onRenew != null) ...[
            const SizedBox(width: 4),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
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
          ],
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      onLongPress: onLongPress,
      child: hasCover
          ? Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.22,
                    child: Image.file(
                      File(item.photoPath),
                      fit: BoxFit.cover,
                      cacheWidth: 640,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          surface.withValues(alpha: 0.88),
                          surface.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                ),
                rowContent,
              ],
            )
          : rowContent,
    );
  }
}
