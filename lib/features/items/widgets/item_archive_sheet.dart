import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/items/widgets/item_icon_picker.dart';

/// Dialog prompting for retention days when archiving an item.
/// Returns the chosen retention days, or `null` if cancelled.
Future<int?> showArchiveItemDialog(
  BuildContext context, {
  required String itemName,
  required int defaultDays,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _ArchiveDaysDialog(
      title: '归档「$itemName」',
      initialDays: defaultDays,
      confirmLabel: '归档',
    ),
  );
}

/// Bottom sheet showing all archived items within their retention window,
/// with one-tap restore, permanent delete, and global retention days setting.
Future<void> showArchivedItemsSheet(BuildContext context) async {
  await context.read<ItemsController>().purgeExpiredArchived();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _ArchivedItemsSheet(),
  );
}

class _ArchiveDaysDialog extends StatefulWidget {
  const _ArchiveDaysDialog({
    required this.title,
    required this.initialDays,
    required this.confirmLabel,
  });

  final String title;
  final int initialDays;
  final String confirmLabel;

  @override
  State<_ArchiveDaysDialog> createState() => _ArchiveDaysDialogState();
}

class _ArchiveDaysDialogState extends State<_ArchiveDaysDialog> {
  static const _presets = [7, 30, 90, 365];
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.initialDays}');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = int.tryParse(_ctrl.text.trim());
    if (v == null || v < 1 || v > 3650) {
      setState(() => _error = '请输入 1~3650 天');
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final current = int.tryParse(_ctrl.text.trim());
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in _presets)
                ChoiceChip(
                  label: Text('$d 天', style: const TextStyle(fontSize: 12)),
                  selected: current == d,
                  onSelected: (_) => setState(() {
                    _ctrl.text = '$d';
                    _error = null;
                  }),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: '保留天数',
              suffixText: '天',
              errorText: _error,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _ArchivedItemsSheet extends StatelessWidget {
  const _ArchivedItemsSheet();

  Future<void> _editDefaultDays(
    BuildContext context,
    ItemsController ctrl,
  ) async {
    final days = await showDialog<int>(
      context: context,
      builder: (_) => _ArchiveDaysDialog(
        title: '默认归档保留天数',
        initialDays: ctrl.defaultArchiveRetentionDays,
        confirmLabel: '保存',
      ),
    );
    if (days == null || !context.mounted) return;
    await ctrl.setDefaultArchiveRetentionDays(days);
    await ctrl.purgeExpiredArchived();
    if (context.mounted) {
      AppSnackbar.success(context, '默认归档保留期已设为 $days 天');
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ItemsController ctrl,
    TrackedItem item,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '彻底删除',
      message: '确定彻底删除「${item.name}」吗？删除后无法恢复。',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) {
      await ctrl.deleteItem(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<ItemsController>();
    final archived = ctrl.archivedItems();
    final scheme = context.colors;
    final muted = context.tokens.muted;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: SheetTitle('已归档 (${archived.length})'),
                  ),
                  TextButton.icon(
                    onPressed: () => _editDefaultDays(context, ctrl),
                    icon: const Icon(LucideIcons.clock, size: 15),
                    label: Text('默认保留 ${ctrl.defaultArchiveRetentionDays} 天'),
                  ),
                ],
              ),
            ),
            if (archived.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 36),
                child: Column(
                  children: [
                    Icon(LucideIcons.archive, size: 32, color: muted),
                    const SizedBox(height: 8),
                    Text(
                      '暂无归档物品',
                      style: TextStyle(fontSize: 13.5, color: muted),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  itemCount: archived.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = archived[index];
                    final remain = item.archiveDaysRemaining(
                      ctrl.defaultArchiveRetentionDays,
                    );
                    final dateStr = DateFormat('yyyy-MM-dd')
                        .format(item.effectiveExpiryDate);
                    return Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            ItemIconAvatar(
                              item: item,
                              color: muted,
                              size: 34,
                              iconSize: 17,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${item.category.label} · $dateStr · 保留剩 $remain 天',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () async {
                                await ctrl.restoreItem(item.id);
                                if (context.mounted) {
                                  AppSnackbar.success(
                                    context,
                                    '已恢复「${item.name}」',
                                  );
                                }
                              },
                              child: const Text(
                                '恢复',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: '彻底删除',
                              icon: Icon(
                                LucideIcons.trash2,
                                size: 16,
                                color: scheme.error,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  _confirmDelete(context, ctrl, item),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
