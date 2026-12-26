import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/utils/app_snackbar.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/entrance.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/widgets/meal_sheet.dart';

class MealDetailsPage extends StatelessWidget {
  const MealDetailsPage({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    MealsController c,
    MealEntry entry,
  ) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '删除饮食记录',
      message: '确定删除「${entry.mealType.label} · ${entry.description}」吗？',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) await c.deleteMeal(entry.id);
  }

  Future<void> _editCalorieGoal(BuildContext context) async {
    final controller = context.read<MealsController>();
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _CalorieGoalDialog(initial: controller.dailyCalorieGoal),
    );
    if (result != null) {
      await controller.setDailyCalorieGoal(result);
      if (context.mounted) {
        AppSnackbar.success(
          context,
          result > 0 ? '每日热量目标已设为 $result kcal' : '已关闭每日热量目标',
        );
      }
    }
  }

  void _previewPhoto(BuildContext context, String path) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Image.file(File(path), fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(dialogContext).top + 12,
              right: 16,
              child: IconButton.filledTonal(
                icon: const Icon(LucideIcons.x),
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MealsController>();
    final scheme = context.colors;
    final today = AppClock.now();
    final grouped = controller.entriesByDay();
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    final todayCal = controller.caloriesOnDay(today);
    final goal = controller.dailyCalorieGoal;
    final streak = controller.currentStreak(today);

    return Scaffold(
      appBar: AppBar(
        title: const Text('饮食记录'),
        actions: [
          IconButton(
            tooltip: '设置每日热量目标',
            icon: const Icon(LucideIcons.target, size: 20),
            onPressed: () => _editCalorieGoal(context),
          ),
          IconButton(
            tooltip: '记录饮食',
            icon: const Icon(LucideIcons.plus),
            onPressed: () => showMealSheet(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: context.pagePadding(16, 8, 16, 36),
        children: [
          Entrance(
            child: Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    label: goal > 0 ? '今日 / 目标' : '今日热量',
                    value: goal > 0 ? '$todayCal / $goal' : '$todayCal kcal',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryCard(label: '连续记录', value: '$streak 天'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryCard(
                    label: '累计记录',
                    value: '${controller.entries.length} 条',
                  ),
                ),
              ],
            ),
          ),
          if (goal > 0) ...[
            const SizedBox(height: 10),
            Entrance(
              index: 1,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '今日热量进度',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: context.tokens.muted,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$todayCal / $goal kcal (${((todayCal * 100) / goal).round()}%)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: todayCal > goal
                                  ? context.tokens.warning
                                  : scheme.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (todayCal / goal).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.7),
                          color: todayCal > goal
                              ? context.tokens.warning
                              : scheme.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (sortedDays.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(LucideIcons.utensils,
                        size: 32, color: context.tokens.muted),
                    const SizedBox(height: 8),
                    Text(
                      '还没有饮食记录，点右上角 + 开始记录今天的第一餐',
                      style: TextStyle(color: context.tokens.muted),
                    ),
                  ],
                ),
              ),
            )
          else
            for (var d = 0; d < sortedDays.length; d++) ...[
              _DaySection(
                day: sortedDays[d],
                meals: grouped[sortedDays[d]]!,
                first: d == 0,
                onEdit: (m) => showMealSheet(context, editing: m),
                onDelete: (m) => _confirmDelete(context, controller, m),
                onPreviewPhoto: (p) => _previewPhoto(context, p),
              ),
            ],
        ],
      ),
    );
  }
}

class _DaySection extends StatelessWidget {
  const _DaySection({
    required this.day,
    required this.meals,
    required this.first,
    required this.onEdit,
    required this.onDelete,
    required this.onPreviewPhoto,
  });

  final DateTime day;
  final List<MealEntry> meals;
  final bool first;
  final ValueChanged<MealEntry> onEdit;
  final ValueChanged<MealEntry> onDelete;
  final ValueChanged<String> onPreviewPhoto;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final dayTotalCal = meals.fold<int>(0, (s, e) => s + (e.calories ?? 0));
    final byType = <MealType, List<MealEntry>>{};
    for (final m in meals) {
      byType.putIfAbsent(m.mealType, () => []).add(m);
    }
    final orderedTypes = [
      for (final t in MealType.values)
        if (byType.containsKey(t)) t,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.only(top: first ? 0 : 14, bottom: 8),
          child: Row(
            children: [
              Text(
                DateFormat('yyyy-MM-dd (E)', 'zh_CN').format(day),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.tokens.muted,
                ),
              ),
              const Spacer(),
              if (dayTotalCal > 0)
                Text(
                  '合计 $dayTotalCal kcal',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: scheme.secondary,
                  ),
                ),
            ],
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var tIdx = 0; tIdx < orderedTypes.length; tIdx++) ...[
                if (tIdx > 0)
                  Divider(
                    height: 1,
                    indent: 16,
                    endIndent: 16,
                    color: scheme.outlineVariant.withValues(alpha: 0.35),
                  ),
                _MealGroupHeader(
                  type: orderedTypes[tIdx],
                  meals: byType[orderedTypes[tIdx]]!,
                ),
                for (final entry in byType[orderedTypes[tIdx]]!)
                  _MealRow(
                    entry: entry,
                    onTap: () => onEdit(entry),
                    onDelete: () => onDelete(entry),
                    onPreviewPhoto: onPreviewPhoto,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MealGroupHeader extends StatelessWidget {
  const _MealGroupHeader({required this.type, required this.meals});

  final MealType type;
  final List<MealEntry> meals;

  @override
  Widget build(BuildContext context) {
    final cal = meals.fold<int>(0, (s, e) => s + (e.calories ?? 0));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: context.colors.secondary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              type.label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: context.colors.secondary,
              ),
            ),
          ),
          if (cal > 0) ...[
            const SizedBox(width: 8),
            Text(
              '$cal kcal',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: context.tokens.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: context.tokens.muted),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealRow extends StatelessWidget {
  const _MealRow({
    required this.entry,
    required this.onTap,
    required this.onDelete,
    required this.onPreviewPhoto,
  });

  final MealEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<String> onPreviewPhoto;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final hasPhoto =
        entry.photoPath.isNotEmpty && File(entry.photoPath).existsSync();
    return ListTile(
      onTap: onTap,
      leading: hasPhoto
          ? GestureDetector(
              onTap: () => onPreviewPhoto(entry.photoPath),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(entry.photoPath),
                  width: 46,
                  height: 46,
                  fit: BoxFit.cover,
                ),
              ),
            )
          : Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Icon(
                LucideIcons.utensils,
                size: 18,
                color: scheme.secondary,
              ),
            ),
      title: Text(
        entry.description.isEmpty ? entry.mealType.label : entry.description,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        entry.calories != null
            ? '${DateFormat('HH:mm').format(entry.eatenAt)} · ${entry.calories} kcal'
            : DateFormat('HH:mm').format(entry.eatenAt),
        style: TextStyle(fontSize: 12, color: context.tokens.muted),
      ),
      trailing: IconButton(
        icon: Icon(LucideIcons.trash2, size: 18, color: context.tokens.muted),
        onPressed: onDelete,
      ),
    );
  }
}

class _CalorieGoalDialog extends StatefulWidget {
  const _CalorieGoalDialog({required this.initial});

  final int initial;

  @override
  State<_CalorieGoalDialog> createState() => _CalorieGoalDialogState();
}

class _CalorieGoalDialogState extends State<_CalorieGoalDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.initial > 0 ? '${widget.initial}' : '',
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('每日热量参考目标'),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: '目标热量 (kcal)',
          hintText: '例如 1800（留空或填 0 关闭）',
          suffixText: 'kcal',
        ),
        onSubmitted: (_) {
          final v = int.tryParse(_ctrl.text.trim()) ?? 0;
          Navigator.of(context).pop(v < 0 ? 0 : v);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(0),
          child: const Text('关闭目标'),
        ),
        FilledButton(
          onPressed: () {
            final v = int.tryParse(_ctrl.text.trim()) ?? 0;
            Navigator.of(context).pop(v < 0 ? 0 : v);
          },
          child: const Text('保存'),
        ),
      ],
    );
  }
}
