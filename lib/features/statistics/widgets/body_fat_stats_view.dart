import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/statistics/widgets/stat_kit.dart';
import 'package:streak/features/statistics/widgets/year_heatmap.dart';

class BodyFatStatsView extends StatelessWidget {
  const BodyFatStatsView({super.key, required this.year});

  final int year;

  static const accentColor = Color(0xFF0EA5E9);

  @override
  Widget build(BuildContext context) {
    final controller = Provider.of<BodyFatController?>(context);
    if (controller == null) return const SizedBox.shrink();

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

    String fmtPct(double? v) => v == null ? '--' : '${v.toStringAsFixed(1)}%';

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
                    icon: LucideIcons.percent,
                    color: accentColor,
                    value: fmtPct(latest?.bodyFatPercent),
                    label: '最新体脂率',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.activity,
                    color: context.tokens.info,
                    value: fmtPct(avg),
                    label: '年度均值',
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
                    value: fmtPct(minV),
                    label: '年度最低',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.arrowUp,
                    color: context.tokens.warning,
                    value: fmtPct(maxV),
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
            title: '年度体脂率趋势 (%)',
            icon: LucideIcons.chartSpline,
            color: accentColor,
            child: SizedBox(
              height: 200,
              child: _BodyFatTrendChart(
                entries: entries,
                average: avg,
                accent: accentColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '月度体脂均值对比',
            icon: LucideIcons.chartColumn,
            color: accentColor,
            child: SizedBox(
              height: 180,
              child: _MonthlyBodyFatBars(
                monthly: monthly,
                accent: accentColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '体脂率记录热力图',
            icon: LucideIcons.calendarCheck,
            color: accentColor,
            child: YearHeatmap(
              year: year,
              dailyCounts: dailyCounts,
              maxCount: 1,
              color: accentColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _BodyFatTrendChart extends StatelessWidget {
  const _BodyFatTrendChart({
    required this.entries,
    required this.average,
    required this.accent,
  });

  final List<BodyFatEntry> entries;
  final double? average;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(
        child: Text(
          '该年份暂无体脂率数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }

    final spots = [
      for (var i = 0; i < entries.length; i++)
        FlSpot(i.toDouble(), entries[i].bodyFatPercent),
    ];
    final vals = entries.map((e) => e.bodyFatPercent).toList();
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
                '${v.toStringAsFixed(0)}%',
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

class _MonthlyBodyFatBars extends StatelessWidget {
  const _MonthlyBodyFatBars({required this.monthly, required this.accent});

  final Map<int, double> monthly;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (monthly.isEmpty) {
      return Center(
        child: Text(
          '暂无月度统计数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }

    final vals = monthly.values.toList();
    final minV = vals.reduce(math.min);
    final maxV = vals.reduce(math.max);
    final span = math.max(maxV - minV, 1.0);
    final minY = math.max(0.0, (minV - span * 0.4).floorToDouble());
    final maxY = (maxV + span * 0.25).ceilToDouble();

    return BarChart(
      BarChartData(
        minY: minY,
        maxY: maxY == minY ? minY + 2 : maxY,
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
              reservedSize: 38,
              getTitlesWidget: (v, _) => Text(
                '${v.toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 10.5, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '${v.toInt()}月',
                  style: TextStyle(fontSize: 10, color: context.tokens.muted),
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
                  toY: monthly[m] ?? minY,
                  fromY: minY,
                  width: 12,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(5),
                  ),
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
