import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_sheet.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> showItemSheet(BuildContext context, {TrackedItem? editing}) {
  return showHubSheet<void>(
    context: context,
    title: editing == null ? '添加物品提醒' : '编辑物品提醒',
    child: _ItemSheetBody(editing: editing),
  );
}

class _ItemSheetBody extends StatefulWidget {
  const _ItemSheetBody({this.editing});

  final TrackedItem? editing;

  @override
  State<_ItemSheetBody> createState() => _ItemSheetBodyState();
}

class _ItemSheetBodyState extends State<_ItemSheetBody> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _noteCtrl;
  late ItemCategory _category;
  late DateTime _expiryDate;
  late int _remindDays;
  String? _error;

  static const _remindPresets = [7, 14, 30, 60];

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _category = e?.category ?? ItemCategory.electronics;
    final now = DateTime.now();
    _expiryDate = e?.expiryDate ?? DateTime(now.year, now.month, now.day + 180);
    _remindDays = e?.remindDaysBefore ?? 30;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入物品名称');
      return;
    }
    final ctrl = context.read<ItemsController>();
    final editing = widget.editing;
    if (editing == null) {
      await ctrl.add(
        name: name,
        category: _category,
        expiryDate: _expiryDate,
        remindDaysBefore: _remindDays,
        note: _noteCtrl.text,
      );
    } else {
      await ctrl.update(
        editing.copyWith(
          name: name,
          category: _category,
          expiryDate: _expiryDate,
          remindDaysBefore: _remindDays,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          clearNote: _noteCtrl.text.trim().isEmpty,
        ),
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  String _formatDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final cat in ItemCategory.values)
              ChoiceChip(
                label: Text(cat.label),
                selected: _category == cat,
                onSelected: (_) => setState(() => _category = cat),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nameCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: '名称',
            hintText: _category == ItemCategory.electronics
                ? '例如 笔记本电脑 / 降噪耳机'
                : '例如 布洛芬 / 眼药水',
            errorText: _error,
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _expiryDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2040),
              );
              if (picked != null && mounted) {
                setState(() => _expiryDate = picked);
              }
            },
            child: Text(
              '${_category == ItemCategory.electronics ? '过保日期' : '有效日期'}：${_formatDate(_expiryDate)}',
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final d in _remindPresets)
              ChoiceChip(
                label: Text('提前 $d 天'),
                selected: _remindDays == d,
                onSelected: (_) => setState(() => _remindDays = d),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _noteCtrl,
          decoration: const InputDecoration(
            labelText: '备注（可选）',
            hintText: '例如 购买渠道 / 存放位置',
          ),
        ),
        const SizedBox(height: 16),
        HubButton(
          label: widget.editing == null ? '保存提醒' : '保存修改',
          onPressed: _save,
        ),
      ],
    );
  }
}
