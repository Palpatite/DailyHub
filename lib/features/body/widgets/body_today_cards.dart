import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/habits/widgets/habit_heatmap.dart';

enum BodySectionFilter { weight, bodyFat, meal }

class BodyTodayCards extends StatelessWidget {
  const BodyTodayCards({
    super.key,
    required this.mode,
    required this.filter,
    required this.compact,
    required this.onOpenWeightDetails,
    required this.onOpenBodyFatDetails,
    required this.onOpenMealDetails,
    required this.onQuickAddWeight,
    required this.onQuickAddBodyFat,
    required this.onQuickAddMeal,
  });

  final HeatmapMode mode;
  final BodySectionFilter filter;
  final bool compact;
  final VoidCallback onOpenWeightDetails;
  final VoidCallback onOpenBodyFatDetails;
  final VoidCallback onOpenMealDetails;
  final VoidCallback onQuickAddWeight;
  final VoidCallback onQuickAddBodyFat;
  final VoidCallback onQuickAddMeal;

  @override
  Widget build(BuildContext context) {
    final weights = context.watch<WeightController>();
    final bodyFats = Provider.of<BodyFatController?>(context);
    final meals = context.watch<MealsController>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (filter == BodySectionFilter.weight)
          _WeightTodayCard(
            controller: weights,
            mode: mode,
            compact: compact,
            onTap: onOpenWeightDetails,
            onQuickAdd: onQuickAddWeight,
          ),
        if (filter == BodySectionFilter.bodyFat && bodyFats != null)
          _BodyFatTodayCard(
            controller: bodyFats,
            mode: mode,
            compact: compact,
            onTap: onOpenBodyFatDetails,
            onQuickAdd: onQuickAddBodyFat,
          ),
        if (filter == BodySectionFilter.meal)
          _MealTodayCard(
            controller: meals,
            mode: mode,
            compact: compact,
            onTap: onOpenMealDetails,
            onQuickAdd: onQuickAddMeal,
          ),
      ],
    );
  }
}

class _BodyFatTodayCard extends StatelessWidget {
  const _BodyFatTodayCard({
    required this.controller,
    required this.mode,
    required this.compact,
    required this.onTap,
    required this.onQuickAdd,
  });

  final BodyFatController controller;
  final HeatmapMode mode;
  final bool compact;
  final VoidCallback onTap;
  final VoidCallback onQuickAdd;

  List<BodyFatEntry> _scopedEntries(DateTime now) {
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    final start = switch (mode) {
      HeatmapMode.week || HeatmapMode.mini =>
        DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
      HeatmapMode.month => DateTime(now.year, now.month, 1),
      HeatmapMode.year => DateTime(now.year, 1, 1),
    };
    return controller.inRange(start, todayEnd);
  }

  String get _periodLabel => switch (mode) {
        HeatmapMode.week || HeatmapMode.mini => '近 7 天趋势',
        HeatmapMode.month => '本月趋势',
        HeatmapMode.year => '今年趋势',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    const accent = Color(0xFF0EA5E9);
    final latest = controller.latest;
    final delta = controller.deltaFromPrevious;
    final scoped = _scopedEntries(AppClock.now());

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(LucideIcons.percent, color: accent, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '体脂率',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            if (delta != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (delta <= 0
                                          ? context.tokens.success
                                          : context.tokens.warning)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)}%',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: delta <= 0
                                        ? context.tokens.success
                                        : context.tokens.warning,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          latest == null
                              ? '尚未记录 · 点右侧 + 添加首条'
                              : '${latest.bodyFatPercent.toStringAsFixed(1)}% · $_periodLabel',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: '记录体脂率',
                    onPressed: onQuickAdd,
                    icon: const Icon(LucideIcons.plus, size: 18),
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 68,
                  child: _MiniBodyFatSparkline(
                    entries: scoped,
                    accent: accent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBodyFatSparkline extends StatelessWidget {
  const _MiniBodyFatSparkline({required this.entries, required this.accent});

  final List<BodyFatEntry> entries;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(
        child: Text(
          '当前周期暂无体脂率记录',
          style: TextStyle(fontSize: 12.5, color: context.tokens.muted),
        ),
      );
    }

    final spots = [
      for (var i = 0; i < entries.length; i++)
        FlSpot(i.toDouble(), entries[i].bodyFatPercent),
    ];
    final values = entries.map((e) => e.bodyFatPercent).toList();
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = math.max(maxV - minV, 1.0);
    final minY = minV - span * 0.25;
    final maxY = maxV + span * 0.25;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(spots.length - 1, 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots.length == 1
                ? [spots.first, FlSpot(1, spots.first.y)]
                : spots,
            isCurved: spots.length > 2,
            color: accent,
            barWidth: 2.4,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length <= 14),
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

class _WeightTodayCard extends StatelessWidget {
  const _WeightTodayCard({
    required this.controller,
    required this.mode,
    required this.compact,
    required this.onTap,
    required this.onQuickAdd,
  });

  final WeightController controller;
  final HeatmapMode mode;
  final bool compact;
  final VoidCallback onTap;
  final VoidCallback onQuickAdd;

  List<WeightEntry> _scopedEntries(DateTime now) {
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    final start = switch (mode) {
      HeatmapMode.week || HeatmapMode.mini =>
        DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
      HeatmapMode.month => DateTime(now.year, now.month, 1),
      HeatmapMode.year => DateTime(now.year, 1, 1),
    };
    return controller.inRange(start, todayEnd);
  }

  String get _periodLabel => switch (mode) {
        HeatmapMode.week || HeatmapMode.mini => '近 7 天趋势',
        HeatmapMode.month => '本月趋势',
        HeatmapMode.year => '今年趋势',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final accent = scheme.primary;
    final latest = controller.latest;
    final delta = controller.deltaFromPrevious;
    final scoped = _scopedEntries(AppClock.now());

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(LucideIcons.scale, color: accent, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '体重',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
                              ),
                            ),
                            if (delta != null) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: (delta <= 0
                                          ? context.tokens.success
                                          : context.tokens.warning)
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: delta <= 0
                                        ? context.tokens.success
                                        : context.tokens.warning,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          latest == null
                              ? '尚未记录 · 点右侧 + 添加首条'
                              : '${latest.weightKg.toStringAsFixed(1)} kg · $_periodLabel',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: '记录体重',
                    onPressed: onQuickAdd,
                    icon: const Icon(LucideIcons.plus, size: 18),
                  ),
                ],
              ),
              if (!compact) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 68,
                  child: _MiniWeightSparkline(
                    entries: scoped,
                    accent: accent,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniWeightSparkline extends StatelessWidget {
  const _MiniWeightSparkline({required this.entries, required this.accent});

  final List<WeightEntry> entries;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(
        child: Text(
          '当前周期暂无称重记录',
          style: TextStyle(fontSize: 12.5, color: context.tokens.muted),
        ),
      );
    }

    final spots = [
      for (var i = 0; i < entries.length; i++)
        FlSpot(i.toDouble(), entries[i].weightKg),
    ];
    final values = entries.map((e) => e.weightKg).toList();
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final span = math.max(maxV - minV, 1.0);
    final minY = minV - span * 0.25;
    final maxY = maxV + span * 0.25;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(spots.length - 1, 1).toDouble(),
        minY: minY,
        maxY: maxY,
        gridData: const FlGridData(show: false),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots.length == 1
                ? [spots.first, FlSpot(1, spots.first.y)]
                : spots,
            isCurved: spots.length > 2,
            curveSmoothness: 0.3,
            color: accent,
            barWidth: 2.6,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: spots.length <= 12,
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                radius: 2.6,
                color: accent,
                strokeWidth: 0,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: 0.24),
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

class _MealTodayCard extends StatelessWidget {
  const _MealTodayCard({
    required this.controller,
    required this.mode,
    required this.compact,
    required this.onTap,
    required this.onQuickAdd,
  });

  final MealsController controller;
  final HeatmapMode mode;
  final bool compact;
  final VoidCallback onTap;
  final VoidCallback onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    final accent = scheme.secondary;
    final now = AppClock.now();
    final todayMeals = controller.entriesOnDay(now);
    final todayCal = controller.caloriesOnDay(now);
    final calGoal = controller.dailyCalorieGoal;
    final latest = todayMeals.isNotEmpty
        ? todayMeals.first
        : (controller.entries.isNotEmpty ? controller.entries.first : null);

    final calPart = todayCal > 0
        ? (calGoal > 0 ? ' · $todayCal / $calGoal kcal' : ' · $todayCal kcal')
        : '';
    final subtitle = todayMeals.isNotEmpty
        ? '今日已记 ${todayMeals.length} 餐$calPart · ${todayMeals.first.mealType.label}：${todayMeals.first.description}'
        : (latest != null
            ? '今日暂未记录 · 最近：${latest.mealType.label} ${latest.description}'
            : '今日暂未记录 · 点右侧 + 添加');

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(LucideIcons.utensils, color: accent, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '饮食',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: '记录饮食',
                    onPressed: onQuickAdd,
                    icon: const Icon(LucideIcons.plus, size: 18),
                  ),
                ],
              ),
              if (calGoal > 0) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (todayCal / calGoal).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.7),
                    color: todayCal > calGoal
                        ? context.tokens.warning
                        : accent,
                  ),
                ),
              ],
              if (!compact) ...[
                const SizedBox(height: 14),
                _MiniMealStrip(
                  controller: controller,
                  mode: mode,
                  accent: accent,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniMealStrip extends StatelessWidget {
  const _MiniMealStrip({
    required this.controller,
    required this.mode,
    required this.accent,
  });

  final MealsController controller;
  final HeatmapMode mode;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final now = AppClock.now();
    final today = DateTime(now.year, now.month, now.day);
    final emptyColor =
        context.colors.surfaceContainerHighest.withValues(alpha: 0.7);

    if (mode == HeatmapMode.week) {
      final days = List.generate(
        7,
        (i) => today.subtract(Duration(days: 6 - i)),
      );
      const names = ['一', '二', '三', '四', '五', '六', '日'];
      return Row(
        children: [
          for (final day in days) ...[
            Expanded(
              child: Column(
                children: [
                  Text(
                    names[day.weekday - 1],
                    style: TextStyle(
                      fontSize: 11,
                      color: context.tokens.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _MealCell(
                    count: controller.countOnDay(day),
                    accent: accent,
                    emptyColor: emptyColor,
                    height: 28,
                    radius: 8,
                    showCount: true,
                  ),
                ],
              ),
            ),
            if (day != days.last) const SizedBox(width: 6),
          ],
        ],
      );
    }

    final count = mode == HeatmapMode.month ? 30 : 84;
    final days = List.generate(
      count,
      (i) => today.subtract(Duration(days: count - 1 - i)),
    );
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final day in days)
          SizedBox(
            width: mode == HeatmapMode.month ? 16 : 10,
            height: mode == HeatmapMode.month ? 16 : 10,
            child: _MealCell(
              count: controller.countOnDay(day),
              accent: accent,
              emptyColor: emptyColor,
              height: mode == HeatmapMode.month ? 16 : 10,
              radius: mode == HeatmapMode.month ? 5 : 3,
              showCount: false,
            ),
          ),
      ],
    );
  }
}

class _MealCell extends StatelessWidget {
  const _MealCell({
    required this.count,
    required this.accent,
    required this.emptyColor,
    required this.height,
    required this.radius,
    required this.showCount,
  });

  final int count;
  final Color accent;
  final Color emptyColor;
  final double height;
  final double radius;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final alpha = switch (count) {
      <= 0 => 0.0,
      1 => 0.35,
      2 => 0.65,
      _ => 0.95,
    };
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: count <= 0 ? emptyColor : accent.withValues(alpha: alpha),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: showCount && count > 0
          ? Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: count >= 2 ? context.colors.onPrimary : accent,
              ),
            )
          : null,
    );
  }
}
