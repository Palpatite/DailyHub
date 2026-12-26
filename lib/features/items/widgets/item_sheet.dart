import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';

Future<void> showItemSheet(
  BuildContext context, {
  TrackedItem? editing,
  ItemCategory initialCategory = ItemCategory.medicine,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _ItemSheet(
      editing: editing,
      initialCategory: initialCategory,
    ),
  );
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({
    this.editing,
    required this.initialCategory,
  });

  final TrackedItem? editing;
  final ItemCategory initialCategory;

  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  static const _leadPresets = [7, 14, 30, 60];

  late ItemCategory _category;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _paoCtrl;
  late final TextEditingController _channelCtrl;

  late DateTime _expiryDate;
  late int _remindDays;
  DateTime? _openedDate;
  DateTime? _purchaseDate;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    final now = DateTime.now();
    _category = e?.category ?? widget.initialCategory;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _locationCtrl = TextEditingController(text: e?.storageLocation ?? '');
    _paoCtrl = TextEditingController(
      text: e?.paoDays != null ? '${e!.paoDays}' : '',
    );
    _channelCtrl = TextEditingController(text: e?.channel ?? '');
    _expiryDate = e?.expiryDate ?? DateTime(now.year + 1, now.month, now.day);
    _remindDays = e?.remindDaysBefore ?? 30;
    _openedDate = e?.openedDate;
    _purchaseDate = e?.purchaseDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _noteCtrl.dispose();
    _locationCtrl.dispose();
    _paoCtrl.dispose();
    _channelCtrl.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime initial) => showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(2015),
        lastDate: DateTime(2045),
      );

  void _applyWarrantyYears(int years) {
    final base = _purchaseDate ?? DateTime.now();
    setState(() {
      _purchaseDate = DateTime(base.year, base.month, base.day);
      _expiryDate = DateTime(base.year + years, base.month, base.day);
    });
  }

  DateTime? get _previewEffectiveExpiry {
    final pao = int.tryParse(_paoCtrl.text.trim());
    if (_category == ItemCategory.medicine &&
        _openedDate != null &&
        pao != null &&
        pao > 0) {
      final paoExp =
          DateTime(_openedDate!.year, _openedDate!.month, _openedDate!.day)
              .add(Duration(days: pao));
      final base =
          DateTime(_expiryDate.year, _expiryDate.month, _expiryDate.day);
      return paoExp.isBefore(base) ? paoExp : base;
    }
    return null;
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _nameError = '请输入物品名称');
      return;
    }
    final pao = int.tryParse(_paoCtrl.text.trim());
    final controller = context.read<ItemsController>();
    final editing = widget.editing;
    if (editing == null) {
      await controller.addItem(
        category: _category,
        name: _nameCtrl.text,
        expiryDate: _expiryDate,
        remindDaysBefore: _remindDays,
        note: _noteCtrl.text,
        storageLocation:
            _category == ItemCategory.medicine ? _locationCtrl.text : '',
        openedDate: _category == ItemCategory.medicine ? _openedDate : null,
        paoDays: _category == ItemCategory.medicine && pao != null && pao > 0
            ? pao
            : null,
        purchaseDate:
            _category == ItemCategory.electronics ? _purchaseDate : null,
        channel: _category == ItemCategory.electronics ? _channelCtrl.text : '',
      );
    } else {
      await controller.updateItem(
        editing.copyWith(
          category: _category,
          name: _nameCtrl.text.trim(),
          expiryDate: _expiryDate,
          remindDaysBefore: _remindDays,
          note: _noteCtrl.text.trim(),
          storageLocation: _category == ItemCategory.medicine
              ? _locationCtrl.text.trim()
              : '',
          openedDate: _category == ItemCategory.medicine ? _openedDate : null,
          clearOpenedDate:
              _category != ItemCategory.medicine || _openedDate == null,
          paoDays: _category == ItemCategory.medicine && pao != null && pao > 0
              ? pao
              : null,
          clearPaoDays: _category != ItemCategory.medicine ||
              pao == null ||
              pao <= 0,
          purchaseDate:
              _category == ItemCategory.electronics ? _purchaseDate : null,
          clearPurchaseDate:
              _category != ItemCategory.electronics || _purchaseDate == null,
          channel: _category == ItemCategory.electronics
              ? _channelCtrl.text.trim()
              : '',
        ),
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(context, editing == null ? '已添加物品并设置提醒' : '已更新物品');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final isMed = _category == ItemCategory.medicine;
    final preview = _previewEffectiveExpiry;
    final fmt = DateFormat('yyyy-MM-dd');

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              widget.editing == null ? '新建物品' : '编辑物品',
              subtitle: isMed ? '记录药品有效期与开封后有效天数' : '记录电子产品购买日与过保日期',
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final cat in ItemCategory.values) ...[
                  if (cat != ItemCategory.values.first)
                    const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      selected: _category == cat,
                      avatar: Icon(
                        cat == ItemCategory.medicine
                            ? LucideIcons.pill
                            : LucideIcons.laptop,
                        size: 16,
                      ),
                      label: Text(cat.label),
                      onSelected: (_) => setState(() => _category = cat),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              autofocus: widget.editing == null,
              decoration: InputDecoration(
                labelText: isMed ? '药品名称' : '设备名称',
                hintText: isMed ? '例如 布洛芬缓释胶囊 / 人工泪液' : '例如 降噪耳机 / 笔记本电脑',
                prefixIcon: Icon(
                  isMed ? LucideIcons.pill : LucideIcons.laptop,
                  size: 18,
                ),
                errorText: _nameError,
              ),
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 12),
            if (!isMed) ...[
              _DateTile(
                icon: LucideIcons.shoppingBag,
                label: '购买日期（可选）',
                value: _purchaseDate == null ? '未填写' : fmt.format(_purchaseDate!),
                onTap: () async {
                  final picked =
                      await _pickDate(_purchaseDate ?? DateTime.now());
                  if (picked != null && mounted) {
                    setState(() => _purchaseDate = picked);
                  }
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ActionChip(
                      label: const Text('+1年'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyWarrantyYears(1),
                    ),
                    const SizedBox(width: 4),
                    ActionChip(
                      label: const Text('+2年'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyWarrantyYears(2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            _DateTile(
              icon: LucideIcons.calendarClock,
              label: isMed ? '药品有效期至' : '保修截止日期',
              value: fmt.format(_expiryDate),
              onTap: () async {
                final picked = await _pickDate(_expiryDate);
                if (picked != null && mounted) {
                  setState(() => _expiryDate = picked);
                }
              },
            ),
            const SizedBox(height: 12),
            Text(
              '提前提醒天数',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.tokens.muted,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final d in _leadPresets)
                  ChoiceChip(
                    label: Text('$d 天'),
                    selected: _remindDays == d,
                    onSelected: (_) => setState(() => _remindDays = d),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (isMed) ...[
              TextField(
                controller: _locationCtrl,
                decoration: const InputDecoration(
                  labelText: '存放位置（可选）',
                  hintText: '例如 客厅药箱 / 冰箱冷藏',
                  prefixIcon: Icon(LucideIcons.mapPin, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _DateTile(
                      icon: LucideIcons.packageOpen,
                      label: '开封日期',
                      value: _openedDate == null
                          ? '未开封'
                          : fmt.format(_openedDate!),
                      onTap: () async {
                        final picked =
                            await _pickDate(_openedDate ?? DateTime.now());
                        if (picked != null && mounted) {
                          setState(() => _openedDate = picked);
                        }
                      },
                      trailing: _openedDate == null
                          ? null
                          : IconButton(
                              icon: const Icon(LucideIcons.x, size: 16),
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  setState(() => _openedDate = null),
                            ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 126,
                    child: TextField(
                      controller: _paoCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '开封有效',
                        hintText: '30',
                        suffixText: '天',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              if (preview != null) ...[
                const SizedBox(height: 6),
                Text(
                  '生效到期日：${fmt.format(preview)}（取原有效期与开封后截止日较早者）',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.primary,
                  ),
                ),
              ],
            ] else ...[
              TextField(
                controller: _channelCtrl,
                decoration: const InputDecoration(
                  labelText: '品牌 / 购买渠道（可选）',
                  hintText: '例如 京东自营 / Apple 官网',
                  prefixIcon: Icon(LucideIcons.store, size: 18),
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '备注（可选）',
                hintText: '序列号、用法用量等',
                prefixIcon: Icon(LucideIcons.pencil, size: 18),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: context.tokens.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.tokens.muted,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
