import 'dart:io';

import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/body/data/meal_entry.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class MealsSection extends StatelessWidget {
  const MealsSection({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MealsController>();
    final todayMeals = controller.mealsForDay(DateTime.now());
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return HubCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.utensils, size: 18, color: accent),
              const SizedBox(width: 8),
              const Text(
                '今日饮食',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onAdd,
                icon: Icon(LucideIcons.plus, size: 18, color: accent),
                tooltip: '记录饮食',
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (todayMeals.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  '今天还没有饮食记录，5 秒随手记一笔',
                  style: TextStyle(color: tokens.muted, fontSize: 13),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < todayMeals.length; i++) ...[
                  if (i > 0)
                    Divider(height: 18, color: tokens.cardBorder, thickness: 1),
                  _MealTile(meal: todayMeals[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _MealTile extends StatelessWidget {
  const _MealTile({required this.meal});

  final MealEntry meal;

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    final tokens = context.tokens;
    final hh = meal.eatenAt.hour.toString().padLeft(2, '0');
    final mm = meal.eatenAt.minute.toString().padLeft(2, '0');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            meal.mealType.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                meal.note,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 2),
              Text(
                '$hh:$mm',
                style: TextStyle(fontSize: 11, color: tokens.muted),
              ),
            ],
          ),
        ),
        if (meal.imageLocalPath != null && meal.imageLocalPath!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(
                File(meal.imageLocalPath!),
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: () => context.read<MealsController>().softDelete(meal.id),
          icon: Icon(LucideIcons.trash2, size: 15, color: tokens.muted),
          tooltip: '删除饮食记录',
        ),
      ],
    );
  }
}
