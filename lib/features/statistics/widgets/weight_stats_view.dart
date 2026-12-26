import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/statistics/widgets/stat_kit.dart';
import 'package:streak/features/statistics/widgets/year_heatmap.dart';

class WeightStatsView extends StatelessWidget {
  const WeightStatsView({super.key, required this.year});

  final int year;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WeightController>();
    final accent = context.colors.primary;
    final entries = controller.inYear(year);
    final latest = controller.latestInYear(year);
    final avg = controller.averageInYear(year);
    final minV = controller.minInYear(year);
    final maxV = controller.maxInYear(year);
    final monthly = controller.monthlyAverages(year);
    final dailyCounts = <String, int>{
      for (final e in controller.dailyCountsInYear(year).entries)
        e.key.dayKey: e.value,
    };

    String fmtKg(double? v) => v == null ? '--' : v.toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatReveal(
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.scale,
                    color: accent,
                    value: fmtKg(latest?.weightKg),
                    label: '最新体重',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.activity,
                    color: context.tokens.info,
                    value: fmtKg(avg),
                    label: '年度均重',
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
                    icon: LucideIcons.arrowDown,
                    color: context.tokens.success,
                    value: fmtKg(minV),
                    label: '年度最低',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.arrowUp,
                    color: context.tokens.warning,
                    value: fmtKg(maxV),
                    label: '年度最高',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '年度体重趋势 (kg)',
            icon: LucideIcons.chartSpline,
            color: accent,
            child: SizedBox(
              height: 200,
              child: _WeightTrendChart(
                entries: entries,
                average: avg,
                accent: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '月度均重对比',
            icon: LucideIcons.chartColumn,
            color: accent,
            child: SizedBox(
              height: 180,
              child: _MonthlyAverageBars(
                monthly: monthly,
                accent: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '称重打卡热力图',
            icon: LucideIcons.calendarCheck,
            color: accent,
            child: YearHeatmap(
              year: year,
              dailyCounts: dailyCounts,
              maxCount: 1,
              color: accent,
            ),
          ),
        ),
      ],
    );
  }
}

class _WeightTrendChart extends StatelessWidget {
  const _WeightTrendChart({
    required this.entries,
    required this.average,
    required this.accent,
  });

  final List<WeightEntry> entries;
  final double? average;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(
        child: Text(
          '该年份暂无称重数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }

    final spots = [
      for (var i = 0; i < entries.length; i++)
        FlSpot(i.toDouble(), entries[i].weightKg),
    ];
    final vals = entries.map((e) => e.weightKg).toList();
    final minV = vals.reduce(math.min);
    final maxV = vals.reduce(math.max);
    final span = math.max(maxV - minV, 1.0);
    final minY = (minV - span * 0.25).floorToDouble();
    final maxY = (maxV + span * 0.25).ceilToDouble();

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(spots.length - 1, 1).toDouble(),
        minY: minY,
        maxY: maxY == minY ? minY + 2 : maxY,
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (average != null)
              HorizontalLine(
                y: average!,
                color: accent.withValues(alpha: 0.45),
                strokeWidth: 1.2,
                dashArray: [5, 4],
              ),
          ],
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.colors.outlineVariant.withValues(alpha: 0.28),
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
              reservedSize: 40,
              getTitlesWidget: (v, _) => Text(
                v.toStringAsFixed(0),
                style: TextStyle(fontSize: 10.5, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max((entries.length / 4).ceilToDouble(), 1),
              getTitlesWidget: (v, _) {
                final i = v.round();
                if (i < 0 || i >= entries.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('MM/dd').format(entries[i].recordedAt),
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
            barWidth: 2.8,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length <= 20),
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

class _MonthlyAverageBars extends StatelessWidget {
  const _MonthlyAverageBars({required this.monthly, required this.accent});

  final Map<int, double> monthly;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (monthly.isEmpty) {
      return Center(
        child: Text(
          '暂无月度对比数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }
    final values = monthly.values.toList();
    final minV = values.reduce(math.min);
    final maxV = values.reduce(math.max);
    final baseY = math.max(0.0, (minV - 3).floorToDouble());
    final topY = (maxV + 2).ceilToDouble();

    return BarChart(
      BarChartData(
        minY: baseY,
        maxY: topY <= baseY ? baseY + 5 : topY,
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
              reservedSize: 36,
              getTitlesWidget: (v, _) => Text(
                v.toStringAsFixed(0),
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
                  fromY: baseY,
                  toY: monthly[m] ?? baseY,
                  width: 12,
                  borderRadius: BorderRadius.circular(5),
                  color: monthly.containsKey(m)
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
