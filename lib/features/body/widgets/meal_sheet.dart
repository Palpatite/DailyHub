import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/utils/app_dirs.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/sheet_type.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';

Future<void> showMealSheet(
  BuildContext context, {
  MealEntry? editing,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _MealSheet(editing: editing),
  );
}

class _MealSheet extends StatefulWidget {
  const _MealSheet({this.editing});

  final MealEntry? editing;

  @override
  State<_MealSheet> createState() => _MealSheetState();
}

class _MealSheetState extends State<_MealSheet> {
  late MealType _mealType;
  late final TextEditingController _descCtrl;
  late final TextEditingController _calCtrl;
  late DateTime _eatenAt;
  late String _photoPath;
  late String _photoHash;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _eatenAt = e?.eatenAt ?? DateTime.now();
    _mealType = e?.mealType ?? _guessMealType(_eatenAt.hour);
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _calCtrl = TextEditingController(
      text: e?.calories != null ? '${e!.calories}' : '',
    );
    _photoPath = e?.photoPath ?? '';
    _photoHash = e?.photoHash ?? '';
  }

  static MealType _guessMealType(int hour) {
    if (hour < 10) return MealType.breakfast;
    if (hour < 15) return MealType.lunch;
    if (hour < 21) return MealType.dinner;
    return MealType.snack;
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _calCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _eatenAt,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _eatenAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _eatenAt.hour,
        _eatenAt.minute,
      );
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final bytes = await File(picked.path).readAsBytes();
      final digest = sha256.convert(bytes).toString();
      final root = await appDataDir();
      final mealsDir = Directory('${root.path}/meals');
      if (!mealsDir.existsSync()) mealsDir.createSync(recursive: true);
      final dot = picked.path.lastIndexOf('.');
      final ext = dot > 0 && dot > picked.path.length - 6
          ? picked.path.substring(dot).toLowerCase()
          : '.jpg';
      final dest = '${mealsDir.path}/meal_${digest.substring(0, 16)}$ext';
      final target = File(dest);
      if (!target.existsSync()) {
        await target.writeAsBytes(bytes, flush: true);
      }
      if (!mounted) return;
      setState(() {
        _photoPath = dest;
        _photoHash = digest;
        _error = null;
      });
    } catch (_) {
      if (mounted) AppSnackbar.warning(context, '未能选择图片');
    }
  }

  Future<void> _save() async {
    if (_descCtrl.text.trim().isEmpty && _photoPath.trim().isEmpty) {
      setState(() => _error = '请输入饮食内容或附上一张图片');
      return;
    }
    final calText = _calCtrl.text.trim();
    final parsedCal = calText.isEmpty ? null : int.tryParse(calText);
    if (calText.isNotEmpty && (parsedCal == null || parsedCal <= 0 || parsedCal > 20000)) {
      setState(() => _error = '请输入有效的热量数值（1 ~ 20000 kcal）');
      return;
    }
    final controller = context.read<MealsController>();
    final editing = widget.editing;
    if (editing == null) {
      await controller.addMeal(
        mealType: _mealType,
        description: _descCtrl.text,
        calories: parsedCal,
        eatenAt: _eatenAt,
        photoPath: _photoPath,
        photoHash: _photoHash,
      );
    } else {
      await controller.updateMeal(
        editing.id,
        mealType: _mealType,
        description: _descCtrl.text,
        calories: parsedCal,
        clearCalories: parsedCal == null,
        eatenAt: _eatenAt,
        photoPath: _photoPath,
        photoHash: _photoPath.isEmpty ? '' : _photoHash,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    AppSnackbar.success(context, editing == null ? '已记录饮食' : '已更新饮食记录');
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
              widget.editing == null ? '记录饮食' : '编辑饮食',
              subtitle: '简单记下这一餐，自动汇入今日热力图与餐次统计',
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final type in MealType.values)
                  ChoiceChip(
                    label: Text(type.label),
                    selected: _mealType == type,
                    onSelected: (_) => setState(() => _mealType = type),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _descCtrl,
              autofocus: widget.editing == null,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: '吃了什么',
                hintText: '例如 杂粮饭 + 清炒西兰花 + 煎鸡胸',
                prefixIcon: const Icon(LucideIcons.utensils, size: 18),
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _calCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: '热量（可选）',
                hintText: '例如 520',
                prefixIcon: Icon(LucideIcons.flame, size: 18),
                suffixText: 'kcal',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickDate,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(LucideIcons.calendar,
                              size: 16, color: context.tokens.muted),
                          const SizedBox(width: 8),
                          Text(
                            DateFormat('yyyy-MM-dd').format(_eatenAt),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(LucideIcons.image, size: 16),
                  label: const Text('选图'),
                ),
                if (Platform.isAndroid || Platform.isIOS) ...[
                  const SizedBox(width: 6),
                  IconButton.outlined(
                    tooltip: '拍照',
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(LucideIcons.camera, size: 17),
                  ),
                ],
              ],
            ),
            if (_photoPath.isNotEmpty && File(_photoPath).existsSync()) ...[
              const SizedBox(height: 12),
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(
                      File(_photoPath),
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: IconButton.filledTonal(
                      icon: const Icon(LucideIcons.x, size: 16),
                      onPressed: () => setState(() {
                        _photoPath = '';
                        _photoHash = '';
                      }),
                    ),
                  ),
                ],
              ),
            ],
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
