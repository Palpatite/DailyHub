import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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
    final bestStreak = controller.longestStreakInYear(year);
    final avgCal = controller.averageDailyCaloriesInYear(year);
    final typeCounts = controller.typeCountsInYear(year);
    final typeCalories = controller.caloriesByTypeInYear(year);
    final dailyCalories = controller.dailyCaloriesInYear(year);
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

    final calDonutEntries = <({String name, Color color, int count})>[
      if ((typeCalories[MealType.breakfast] ?? 0) > 0)
        (
          name: MealType.breakfast.label,
          color: context.tokens.warning,
          count: typeCalories[MealType.breakfast]!,
        ),
      if ((typeCalories[MealType.lunch] ?? 0) > 0)
        (
          name: MealType.lunch.label,
          color: context.colors.primary,
          count: typeCalories[MealType.lunch]!,
        ),
      if ((typeCalories[MealType.dinner] ?? 0) > 0)
        (
          name: MealType.dinner.label,
          color: context.tokens.info,
          count: typeCalories[MealType.dinner]!,
        ),
      if ((typeCalories[MealType.snack] ?? 0) > 0)
        (
          name: MealType.snack.label,
          color: context.tokens.success,
          count: typeCalories[MealType.snack]!,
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
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        StatReveal(
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.flame,
                    color: context.tokens.warning,
                    value: avgCal == null ? '--' : '${avgCal.round()}',
                    label: '日均热量 (kcal)',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.trophy,
                    color: context.tokens.info,
                    value: '$bestStreak',
                    label: '年内最长连续',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '每日热量趋势 (kcal)',
            icon: LucideIcons.chartSpline,
            color: context.tokens.warning,
            child: SizedBox(
              height: 185,
              child: _DailyCalorieTrend(
                dailyCalories: dailyCalories,
                goal: controller.dailyCalorieGoal,
                accent: context.tokens.warning,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: calDonutEntries.isNotEmpty ? '分餐热量分布 (kcal)' : '餐次分布',
            icon: LucideIcons.chartPie,
            color: accent,
            child: (calDonutEntries.isNotEmpty ? calDonutEntries : donutEntries)
                    .isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        '该年份暂无饮食记录',
                        style: TextStyle(color: context.tokens.muted),
                      ),
                    ),
                  )
                : HabitDonut(
                    entries: calDonutEntries.isNotEmpty
                        ? calDonutEntries
                        : donutEntries,
                  ),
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

class _DailyCalorieTrend extends StatelessWidget {
  const _DailyCalorieTrend({
    required this.dailyCalories,
    required this.goal,
    required this.accent,
  });

  final Map<DateTime, int> dailyCalories;
  final int goal;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (dailyCalories.isEmpty) {
      return Center(
        child: Text(
          '记录饮食热量后将展示每日摄入曲线',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }
    final days = dailyCalories.keys.toList()..sort();
    final spots = [
      for (var i = 0; i < days.length; i++)
        FlSpot(i.toDouble(), dailyCalories[days[i]]!.toDouble()),
    ];
    final maxV = dailyCalories.values.fold<int>(goal, math.max).toDouble();
    final maxY = ((maxV * 1.15) / 100).ceil() * 100.0;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(spots.length - 1, 1).toDouble(),
        minY: 0,
        maxY: math.max(maxY, 500),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (goal > 0)
              HorizontalLine(
                y: goal.toDouble(),
                color: context.colors.primary.withValues(alpha: 0.5),
                strokeWidth: 1.2,
                dashArray: [5, 4],
              ),
          ],
        ),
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
              reservedSize: 42,
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: TextStyle(fontSize: 10, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max((days.length / 4).ceilToDouble(), 1),
              getTitlesWidget: (v, _) {
                final i = v.round();
                if (i < 0 || i >= days.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('MM/dd').format(days[i]),
                    style:
                        TextStyle(fontSize: 10, color: context.tokens.muted),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots.length == 1
                ? [spots.first, FlSpot(1, spots.first.y)]
                : spots,
            isCurved: spots.length > 2,
            color: accent,
            barWidth: 2.6,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length <= 20),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: 0.22),
                  accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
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
