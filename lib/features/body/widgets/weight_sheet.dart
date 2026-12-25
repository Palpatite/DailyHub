import 'package:daily_hub/core/widgets/hub_button.dart';
import 'package:daily_hub/core/widgets/hub_sheet.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

double? parseValidWeightKg(String raw) {
  final parsed = double.tryParse(raw.trim());
  if (parsed == null || !parsed.isFinite || parsed <= 0 || parsed > 400) {
    return null;
  }
  return parsed;
}

Future<void> showWeightSheet(BuildContext context) {
  return showHubSheet<void>(
    context: context,
    title: '记录体重',
    child: const _WeightSheetBody(),
  );
}

class _WeightSheetBody extends StatefulWidget {
  const _WeightSheetBody();

  @override
  State<_WeightSheetBody> createState() => _WeightSheetBodyState();
}

class _WeightSheetBodyState extends State<_WeightSheetBody> {
  final _weightCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _recordedAt = DateTime.now();
  String? _error;

  @override
  void dispose() {
    _weightCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final parsed = parseValidWeightKg(_weightCtrl.text);
    if (parsed == null) {
      setState(() => _error = '请输入有效体重（0 ~ 400 kg）');
      return;
    }
    await context.read<WeightController>().add(
          weightKg: parsed,
          recordedAt: _recordedAt,
          note: _noteCtrl.text,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _weightCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: InputDecoration(
            labelText: '体重（kg）',
            hintText: '例如 68.5',
            errorText: _error,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _noteCtrl,
          decoration: const InputDecoration(
            labelText: '备注（可选）',
            hintText: '例如 晨起空腹',
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _recordedAt,
                firstDate: DateTime(2015),
                lastDate: DateTime.now(),
              );
              if (picked != null) {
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
            },
            child: Text(
              '日期：${_recordedAt.year}-${_recordedAt.month.toString().padLeft(2, '0')}-${_recordedAt.day.toString().padLeft(2, '0')}',
            ),
          ),
        ),
        const SizedBox(height: 12),
        HubButton(label: '保存记录', onPressed: _save),
      ],
    );
  }
}
