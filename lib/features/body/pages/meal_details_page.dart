import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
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

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MealsController>();
    final scheme = context.colors;
    final grouped = controller.entriesByDay();
    final sortedDays = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    final todayCount = controller.countOnDay(DateTime.now());
    final streak = controller.currentStreak();

    return Scaffold(
      appBar: AppBar(
        title: const Text('饮食记录'),
        actions: [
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
                  child: _SummaryCard(label: '今日餐数', value: '$todayCount 餐'),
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
              Padding(
                padding: EdgeInsets.only(top: d == 0 ? 0 : 14, bottom: 8),
                child: Text(
                  DateFormat('yyyy-MM-dd (E)', 'zh_CN').format(sortedDays[d]),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.tokens.muted,
                  ),
                ),
              ),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < grouped[sortedDays[d]]!.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                          color: scheme.outlineVariant.withValues(alpha: 0.35),
                        ),
                      _MealRow(
                        entry: grouped[sortedDays[d]]![i],
                        onTap: () => showMealSheet(
                          context,
                          editing: grouped[sortedDays[d]]![i],
                        ),
                        onDelete: () => _confirmDelete(
                          context,
                          controller,
                          grouped[sortedDays[d]]![i],
                        ),
                      ),
                    ],
                  ],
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
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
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
  });

  final MealEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final hasPhoto =
        entry.photoPath.isNotEmpty && File(entry.photoPath).existsSync();
    return ListTile(
      onTap: onTap,
      leading: hasPhoto
          ? ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(entry.photoPath),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
              ),
            )
          : Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                entry.mealType.label.substring(0, 1),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: scheme.secondary,
                ),
              ),
            ),
      title: Text(
        entry.description.isEmpty ? entry.mealType.label : entry.description,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${entry.mealType.label} · ${DateFormat('HH:mm').format(entry.eatenAt)}',
        style: TextStyle(fontSize: 12, color: context.tokens.muted),
      ),
      trailing: IconButton(
        icon: Icon(LucideIcons.trash2, size: 18, color: context.tokens.muted),
        onPressed: onDelete,
      ),
    );
  }
}
