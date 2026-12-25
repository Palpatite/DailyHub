import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/app/theme/hub_motion.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/body/data/habit.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HabitsSection extends StatelessWidget {
  const HabitsSection({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HabitsController>();
    final habits = controller.activeHabits;
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return HubCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.flame, size: 18, color: accent),
              const SizedBox(width: 8),
              const Text(
                '今日习惯',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onAdd,
                icon: Icon(LucideIcons.plus, size: 18, color: accent),
                tooltip: '新建习惯',
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (habits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  '还没有习惯，点右上角 + 建一个开始连续打卡',
                  style: TextStyle(color: tokens.muted, fontSize: 13),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < habits.length; i++) ...[
                  if (i > 0)
                    Divider(height: 20, color: tokens.cardBorder, thickness: 1),
                  _HabitRow(habit: habits[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({required this.habit});

  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final doneToday = habit.isCompletedOn(today);
    final streak = habit.currentStreak(today: today);
    final best = habit.bestStreak();
    final color = Color(habit.colorValue);
    final tokens = context.tokens;

    final recent14 = List.generate(
      14,
      (i) => DateTime(today.year, today.month, today.day - (13 - i)),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GestureDetector(
              key: Key('habit_toggle_${habit.id}'),
              onTap: () =>
                  context.read<HabitsController>().toggleDay(habit.id, today),
              child: AnimatedScale(
                scale: doneToday ? 1.06 : 1.0,
                duration: HubMotion.quick,
                curve: HubMotion.bouncy,
                child: AnimatedContainer(
                  duration: HubMotion.fast,
                  curve: HubMotion.emphasized,
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: doneToday ? color : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: doneToday
                          ? color
                          : tokens.muted.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: HubMotion.fast,
                    switchInCurve: HubMotion.bouncy,
                    child: doneToday
                        ? const Icon(
                            LucideIcons.check,
                            key: ValueKey('checked'),
                            size: 16,
                            color: Colors.white,
                          )
                        : const SizedBox.shrink(key: ValueKey('unchecked')),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                habit.name,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  decoration: doneToday ? TextDecoration.lineThrough : null,
                  color: doneToday
                      ? tokens.muted
                      : context.colors.onSurface,
                ),
              ),
            ),
            if (best > 0) ...[
              Text(
                '最佳 $best',
                style: TextStyle(fontSize: 11, color: tokens.muted),
              ),
              const SizedBox(width: 8),
            ],
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$streak 天',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () =>
                  context.read<HabitsController>().softDelete(habit.id),
              icon: Icon(LucideIcons.trash2, size: 15, color: tokens.muted),
              tooltip: '删除习惯',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final day in recent14)
              Expanded(
                child: Container(
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: habit.isCompletedOn(day)
                        ? color
                        : tokens.muted.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
