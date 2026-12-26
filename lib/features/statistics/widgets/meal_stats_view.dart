import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/statistics/widgets/stat_donut.dart';
import 'package:streak/features/statistics/widgets/stat_kit.dart';
import 'package:streak/features/statistics/widgets/year_heatmap.dart';

class MealStatsView extends StatelessWidget {
  const MealStatsView({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<MealsController>();
    final accent = context.colors.secondary;
    final inYear = controller.inYear(year);
    final dailyMap = controller.dailyCountsInYear(year);
    final dailyCounts = <String, int>{
      for (final e in dailyMap.entries) e.key.dayKey: e.value,
    };
    final recordedDays = dailyMap.length;
    final streak = controller.currentStreak();
    final typeCounts = controller.typeCountsInYear(year);
    final monthly = controller.monthlyCounts(year);

    final donutEntries = <({String name, Color color, int count})>[
      if ((typeCounts[MealType.breakfast] ?? 0) > 0)
        (
          name: MealType.breakfast.label,
          color: context.tokens.warning,
          count: typeCounts[MealType.breakfast]!,
        ),
      if ((typeCounts[MealType.lunch] ?? 0) > 0)
        (
          name: MealType.lunch.label,
          color: context.colors.primary,
          count: typeCounts[MealType.lunch]!,
        ),
      if ((typeCounts[MealType.dinner] ?? 0) > 0)
        (
          name: MealType.dinner.label,
          color: context.tokens.info,
          count: typeCounts[MealType.dinner]!,
        ),
      if ((typeCounts[MealType.snack] ?? 0) > 0)
        (
          name: MealType.snack.label,
          color: context.tokens.success,
          count: typeCounts[MealType.snack]!,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatReveal(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: YearHeatmap(
                year: year,
                dailyCounts: dailyCounts,
                maxCount: 3,
                color: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.utensils,
                    color: accent,
                    value: '${inYear.length}',
                    label: '年度总餐数',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.calendarCheck,
                    color: context.tokens.success,
                    value: '$recordedDays',
                    label: '已记录天数',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.flame,
                    color: context.tokens.warning,
                    value: '$streak',
                    label: '连续天数',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '餐次分布',
            icon: LucideIcons.chartPie,
            color: accent,
            child: donutEntries.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        '该年份暂无饮食记录',
                        style: TextStyle(color: context.tokens.muted),
                      ),
                    ),
                  )
                : HabitDonut(entries: donutEntries),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '月度记录趋势',
            icon: LucideIcons.chartColumn,
            color: accent,
            child: SizedBox(
              height: 180,
              child: _MonthlyMealBars(monthly: monthly, accent: accent),
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthlyMealBars extends StatelessWidget {
  const _MonthlyMealBars({required this.monthly, required this.accent});

  final Map<int, int> monthly;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final maxCount = monthly.values.fold<int>(0, math.max);
    if (maxCount == 0) {
      return Center(
        child: Text(
          '暂无月度饮食数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: math.max(maxCount + 2, 4).toDouble(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.colors.outlineVariant.withValues(alpha: 0.25),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: TextStyle(fontSize: 10, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${v.toInt()}月',
                  style: TextStyle(fontSize: 9.5, color: context.tokens.muted),
                ),
              ),
            ),
          ),
        ),
        barGroups: [
          for (var m = 1; m <= 12; m++)
            BarChartGroupData(
              x: m,
              barRods: [
                BarChartRodData(
                  toY: (monthly[m] ?? 0).toDouble(),
                  width: 12,
                  borderRadius: BorderRadius.circular(5),
                  color: (monthly[m] ?? 0) > 0
                      ? accent
                      : context.colors.surfaceContainerHighest,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
