import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/weight_controller.dart';

Future<void> showWeightSheet(
  BuildContext context, {
  WeightEntry? editing,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _WeightSheet(editing: editing),
  );
}

class _WeightSheet extends StatefulWidget {
  const _WeightSheet({this.editing});

  final WeightEntry? editing;

  @override
  State<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<_WeightSheet> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _recordedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _weightCtrl = TextEditingController(
      text: e == null ? '' : e.weightKg.toStringAsFixed(1),
    );
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _recordedAt = e?.recordedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _recordedAt,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _recordedAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _recordedAt.hour,
        _recordedAt.minute,
      );
    });
  }

  Future<void> _save() async {
    final raw = _weightCtrl.text.trim().replaceAll(',', '.');
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 500) {
      setState(() => _error = '请输入有效的体重数值（0 ~ 500 kg）');
      return;
    }
    final controller = context.read<WeightController>();
    final editing = widget.editing;
    if (editing == null) {
      await controller.addWeight(
        weightKg: parsed,
        recordedAt: _recordedAt,
        note: _noteCtrl.text,
      );
    } else {
      await controller.updateWeight(
        editing.id,
        weightKg: parsed,
        recordedAt: _recordedAt,
        note: _noteCtrl.text,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(context, editing == null ? '已记录体重' : '已更新体重记录');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              widget.editing == null ? '记录体重' : '编辑体重',
              subtitle: '记录当前体重，自动同步今日与统计趋势图',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _weightCtrl,
              autofocus: widget.editing == null,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '体重 (kg)',
                hintText: '例如 65.4',
                prefixIcon: const Icon(LucideIcons.scale, size: 18),
                suffixText: 'kg',
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickDate,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.calendar,
                        size: 18, color: context.tokens.muted),
                    const SizedBox(width: 10),
                    Text(
                      '记录日期',
                      style: TextStyle(
                        fontSize: 14,
                        color: context.tokens.muted,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      DateFormat('yyyy-MM-dd').format(_recordedAt),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '备注（可选）',
                hintText: '例如 晨起空腹、运动后…',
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
