import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_date_picker.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';

Future<void> showBodyFatSheet(
  BuildContext context, {
  BodyFatEntry? editing,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _BodyFatSheet(editing: editing),
  );
}

class _BodyFatSheet extends StatefulWidget {
  const _BodyFatSheet({this.editing});

  final BodyFatEntry? editing;

  @override
  State<_BodyFatSheet> createState() => _BodyFatSheetState();
}

class _BodyFatSheetState extends State<_BodyFatSheet> {
  late final TextEditingController _pctCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _recordedAt;
  bool _overwriteSameDay = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _pctCtrl = TextEditingController(
      text: e == null ? '' : e.bodyFatPercent.toStringAsFixed(1),
    );
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _recordedAt = e?.recordedAt ?? DateTime.now();
  }

  @override
  void dispose() {
    _pctCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showAppDatePicker(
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
    final raw = _pctCtrl.text.trim().replaceAll(',', '.');
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed < 1 || parsed > 80) {
      setState(() => _error = '请输入有效的体脂率数值（1 ~ 80 %）');
      return;
    }
    final controller = context.read<BodyFatController>();
    final editing = widget.editing;
    var updatedExisting = false;
    if (editing == null) {
      final sameDay =
          _overwriteSameDay ? controller.latestOnDay(_recordedAt) : null;
      if (sameDay != null) {
        await controller.updateBodyFat(
          sameDay.id,
          bodyFatPercent: parsed,
          recordedAt: _recordedAt,
          note: _noteCtrl.text.trim().isEmpty ? sameDay.note : _noteCtrl.text,
        );
        updatedExisting = true;
      } else {
        await controller.addBodyFat(
          bodyFatPercent: parsed,
          recordedAt: _recordedAt,
          note: _noteCtrl.text,
        );
      }
    } else {
      await controller.updateBodyFat(
        editing.id,
        bodyFatPercent: parsed,
        recordedAt: _recordedAt,
        note: _noteCtrl.text,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(
      context,
      editing != null || updatedExisting ? '已更新体脂率记录' : '已记录体脂率',
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final controller = context.watch<BodyFatController>();
    final sameDay =
        widget.editing == null ? controller.latestOnDay(_recordedAt) : null;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(widget.editing == null ? '记录体脂率' : '编辑体脂率'),
            const SizedBox(height: 16),
            TextField(
              controller: _pctCtrl,
              autofocus: widget.editing == null,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '体脂率 (%)',
                prefixIcon: const Icon(LucideIcons.percent, size: 18),
                suffixText: '%',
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
                    Icon(LucideIcons.calendar, size: 18, color: muted),
                    const SizedBox(width: 10),
                    Text(
                      '记录日期',
                      style: TextStyle(fontSize: 14, color: muted),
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
            if (sameDay != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.22),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '该日已有记录：体脂 ${sameDay.bodyFatPercent.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text(
                            '覆盖更新',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          selected: _overwriteSameDay,
                          onSelected: (_) =>
                              setState(() => _overwriteSameDay = true),
                          visualDensity: VisualDensity.compact,
                        ),
                        ChoiceChip(
                          label: const Text(
                            '追加新条',
                            style: TextStyle(fontSize: 11.5),
                          ),
                          selected: !_overwriteSameDay,
                          onSelected: (_) =>
                              setState(() => _overwriteSameDay = false),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: '备注（可选）',
                prefixIcon: Icon(LucideIcons.stickyNote, size: 18),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(
                widget.editing != null || (sameDay != null && _overwriteSameDay)
                    ? '更新记录'
                    : '保存体脂率',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
