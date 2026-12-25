import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_sheet.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> showHabitSheet(BuildContext context) {
  return showHubSheet<void>(
    context: context,
    title: '新建习惯',
    child: const _HabitSheetBody(),
  );
}

class _HabitSheetBody extends StatefulWidget {
  const _HabitSheetBody();

  @override
  State<_HabitSheetBody> createState() => _HabitSheetBodyState();
}

class _HabitSheetBodyState extends State<_HabitSheetBody> {
  final _nameCtrl = TextEditingController();
  Color _color = AppPalette.habitColors.first;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请输入习惯名称');
      return;
    }
    await context.read<HabitsController>().create(
          name: name,
          colorValue: _color.toARGB32(),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nameCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: '习惯名称',
            hintText: '例如 每天喝水 2L / 跑步 20 分钟',
            errorText: _error,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in AppPalette.habitColors)
              GestureDetector(
                onTap: () => setState(() => _color = c),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: _color == c
                        ? Border.all(
                            color: Theme.of(context).colorScheme.onSurface,
                            width: 2.5,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        HubButton(label: '创建习惯', onPressed: _save),
      ],
    );
  }
}
