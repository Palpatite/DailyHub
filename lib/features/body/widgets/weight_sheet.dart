import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_date_picker.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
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
  late final TextEditingController _bodyFatCtrl;
  late final TextEditingController _noteCtrl;
  late DateTime _recordedAt;
  bool _overwriteSameDay = true;
  bool _bodyFatEditedByUser = false;
  bool _saving = false;
  BodyFatEntry? _linkedBodyFat;
  String? _error;
  String? _bodyFatError;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _weightCtrl = TextEditingController(
      text: e == null ? '' : e.weightKg.toStringAsFixed(1),
    );
    _bodyFatCtrl = TextEditingController();
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _recordedAt = e?.recordedAt ?? DateTime.now();

    if (e != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final bfCtrl = Provider.of<BodyFatController?>(context, listen: false);
        final existingBf = bfCtrl?.latestOnDay(e.recordedAt);
        if (existingBf != null && !_bodyFatEditedByUser) {
          setState(() {
            _linkedBodyFat = existingBf;
            _bodyFatCtrl.text = existingBf.bodyFatPercent.toStringAsFixed(1);
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _bodyFatCtrl.dispose();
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
    final nextDate = DateTime(
      picked.year,
      picked.month,
      picked.day,
      _recordedAt.hour,
      _recordedAt.minute,
    );
    setState(() {
      _recordedAt = nextDate;
      if (widget.editing != null) {
        final bfCtrl = Provider.of<BodyFatController?>(context, listen: false);
        _linkedBodyFat = bfCtrl?.latestOnDay(nextDate);
        if (!_bodyFatEditedByUser) {
          _bodyFatCtrl.text = _linkedBodyFat == null
              ? ''
              : _linkedBodyFat!.bodyFatPercent.toStringAsFixed(1);
        }
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final raw = _weightCtrl.text.trim().replaceAll(',', '.');
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 500) {
      setState(() => _error = '请输入有效的体重数值（0 ~ 500 kg）');
      return;
    }
    final bfRaw = _bodyFatCtrl.text.trim().replaceAll(',', '.');
    double? parsedBf;
    if (bfRaw.isNotEmpty) {
      parsedBf = double.tryParse(bfRaw);
      if (parsedBf == null ||
          !parsedBf.isFinite ||
          parsedBf < 1 ||
          parsedBf > 80) {
        setState(() => _bodyFatError = '请输入有效的体脂率数值（1 ~ 80 %）');
        return;
      }
    }

    setState(() => _saving = true);
    final controller = context.read<WeightController>();
    final bfCtrl = Provider.of<BodyFatController?>(context, listen: false);
    final editing = widget.editing;
    var updatedExistingWeight = false;
    var savedBodyFat = false;

    try {
      if (editing == null) {
        final sameDayWeight =
            _overwriteSameDay ? controller.latestOnDay(_recordedAt) : null;
        if (sameDayWeight != null) {
          await controller.updateWeight(
            sameDayWeight.id,
            weightKg: parsed,
            recordedAt: sameDayWeight.recordedAt,
            note: _noteCtrl.text.trim().isEmpty
                ? sameDayWeight.note
                : _noteCtrl.text,
          );
          updatedExistingWeight = true;
        } else {
          await controller.addWeight(
            weightKg: parsed,
            recordedAt: _recordedAt,
            note: _noteCtrl.text,
          );
        }

        if (parsedBf != null && bfCtrl != null) {
          final sameDayBf =
              _overwriteSameDay ? bfCtrl.latestOnDay(_recordedAt) : null;
          if (sameDayBf != null) {
            await bfCtrl.updateBodyFat(
              sameDayBf.id,
              bodyFatPercent: parsedBf,
              recordedAt: sameDayBf.recordedAt,
              note: sameDayBf.note.isNotEmpty ? sameDayBf.note : _noteCtrl.text,
            );
          } else {
            await bfCtrl.addBodyFat(
              bodyFatPercent: parsedBf,
              recordedAt: _recordedAt,
              note: _noteCtrl.text,
            );
          }
          savedBodyFat = true;
        }
      } else {
        await controller.updateWeight(
          editing.id,
          weightKg: parsed,
          recordedAt: _recordedAt,
          note: _noteCtrl.text,
        );
        if (_bodyFatEditedByUser && parsedBf != null && bfCtrl != null) {
          final targetBf = _linkedBodyFat ?? bfCtrl.latestOnDay(_recordedAt);
          if (targetBf != null) {
            await bfCtrl.updateBodyFat(
              targetBf.id,
              bodyFatPercent: parsedBf,
              recordedAt: targetBf.recordedAt,
              note: targetBf.note,
            );
          } else {
            await bfCtrl.addBodyFat(
              bodyFatPercent: parsedBf,
              recordedAt: _recordedAt,
              note: _noteCtrl.text,
            );
          }
          savedBodyFat = true;
        }
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    final msg = editing != null || updatedExistingWeight
        ? (savedBodyFat ? '已更新体重与体脂率' : '已更新体重记录')
        : (savedBodyFat ? '已记录体重与体脂率' : '已记录体重');
    AppSnackbar.success(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    final weightCtrl = context.watch<WeightController>();
    final bfCtrl = Provider.of<BodyFatController?>(context);
    final sameDayWeight =
        widget.editing == null ? weightCtrl.latestOnDay(_recordedAt) : null;
    final sameDayBf =
        widget.editing == null ? bfCtrl?.latestOnDay(_recordedAt) : null;
    final hasSameDay = sameDayWeight != null || sameDayBf != null;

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
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _weightCtrl,
              autofocus: widget.editing == null,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: '体重 (kg)',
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
            TextField(
              controller: _bodyFatCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText:
                    widget.editing == null ? '同步记录体脂率（可选）' : '当日体脂率（可选）',
                prefixIcon: const Icon(LucideIcons.percent, size: 18),
                suffixText: '%',
                errorText: _bodyFatError,
              ),
              onChanged: (_) {
                _bodyFatEditedByUser = true;
                if (_bodyFatError != null) {
                  setState(() => _bodyFatError = null);
                }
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
            if (hasSameDay) ...[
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
                      '该日已有记录：${[
                        if (sameDayWeight != null)
                          '体重 ${sameDayWeight.weightKg.toStringAsFixed(1)} kg',
                        if (sameDayBf != null)
                          '体脂 ${sameDayBf.bodyFatPercent.toStringAsFixed(1)}%',
                      ].join(' · ')}',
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
              onPressed: _saving ? null : _save,
              icon: const Icon(LucideIcons.check, size: 18),
              label: Text(
                widget.editing != null ||
                        (sameDayWeight != null && _overwriteSameDay)
                    ? '更新记录'
                    : '保存体重',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
