import 'dart:io';

import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_sheet.dart';
import 'package:daily_hub/features/body/data/meal_entry.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

Future<void> showMealSheet(BuildContext context) {
  return showHubSheet<void>(
    context: context,
    title: '记录饮食',
    child: const _MealSheetBody(),
  );
}

class _MealSheetBody extends StatefulWidget {
  const _MealSheetBody();

  @override
  State<_MealSheetBody> createState() => _MealSheetBodyState();
}

class _MealSheetBodyState extends State<_MealSheetBody> {
  final _noteCtrl = TextEditingController();
  MealType _type = _defaultMealType();
  String? _imagePath;
  String? _error;

  static MealType _defaultMealType() {
    final hour = DateTime.now().hour;
    if (hour < 10) return MealType.breakfast;
    if (hour < 15) return MealType.lunch;
    if (hour < 21) return MealType.dinner;
    return MealType.snack;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final docsDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory('${docsDir.path}${Platform.pathSeparator}daily_hub_media');
      if (!mediaDir.existsSync()) {
        await mediaDir.create(recursive: true);
      }
      final ext = picked.path.contains('.') ? picked.path.split('.').last : 'jpg';
      final savedPath =
          '${mediaDir.path}${Platform.pathSeparator}meal_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await File(picked.path).copy(savedPath);
      if (mounted) {
        setState(() => _imagePath = savedPath);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = '无法读取所选图片，请重试');
      }
    }
  }

  Future<void> _save() async {
    final note = _noteCtrl.text.trim();
    if (note.isEmpty) {
      setState(() => _error = '简单写一句吃了什么');
      return;
    }
    await context.read<MealsController>().add(
          mealType: _type,
          note: note,
          imageLocalPath: _imagePath,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final t in MealType.values)
              ChoiceChip(
                label: Text(t.label),
                selected: _type == t,
                onSelected: (_) => setState(() => _type = t),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _noteCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: '吃了什么',
            hintText: '例如 鸡胸肉沙拉 + 美式咖啡',
            errorText: _error,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            TextButton.icon(
              onPressed: _pickImage,
              icon: Icon(LucideIcons.image, size: 16, color: accent),
              label: Text(_imagePath == null ? '附一张照片（可选）' : '更换照片'),
            ),
            if (_imagePath != null)
              TextButton(
                onPressed: () => setState(() => _imagePath = null),
                child: const Text('移除'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        HubButton(label: '保存饮食', onPressed: _save),
      ],
    );
  }
}
