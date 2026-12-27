import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/statistics/widgets/stat_kit.dart';

class BodyCombinedStatsView extends StatelessWidget {
  const BodyCombinedStatsView({super.key, required this.year});

  final int year;

  static const bodyFatColor = Color(0xFF0EA5E9);

  @override
  Widget build(BuildContext context) {
    final weightCtrl = context.watch<WeightController>();
    final bodyFatCtrl = Provider.of<BodyFatController?>(context);
    final weightColor = context.colors.primary;

    final weights = weightCtrl.inYear(year);
    final bodyFats = bodyFatCtrl?.inYear(year) ?? const <BodyFatEntry>[];
    final latestWeight = weightCtrl.latestInYear(year)?.weightKg;
    final latestBf = bodyFatCtrl?.latestInYear(year)?.bodyFatPercent;

    final double? fatMass = (latestWeight != null && latestBf != null)
        ? latestWeight * latestBf / 100.0
        : null;
    final double? leanMass =
        (latestWeight != null && fatMass != null) ? latestWeight - fatMass : null;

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
                    color: weightColor,
                    value: latestWeight == null
                        ? '--'
                        : '${latestWeight.toStringAsFixed(1)}kg',
                    label: '最新体重',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.percent,
                    color: bodyFatColor,
                    value: latestBf == null
                        ? '--'
                        : '${latestBf.toStringAsFixed(1)}%',
                    label: '最新体脂率',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (leanMass != null && fatMass != null) ...[
          const SizedBox(height: 12),
          StatReveal(
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: MiniStat(
                      icon: LucideIcons.dumbbell,
                      color: context.tokens.success,
                      value: '${leanMass.toStringAsFixed(1)}kg',
                      label: '估算瘦体重',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: MiniStat(
                      icon: LucideIcons.flame,
                      color: context.tokens.warning,
                      value: '${fatMass.toStringAsFixed(1)}kg',
                      label: '估算脂肪重',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '体重 × 体脂率双轴对比',
            icon: LucideIcons.chartSpline,
            color: weightColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _LegendItem(
                      color: weightColor,
                      label: '体重 (kg · 左轴)',
                      dashed: false,
                    ),
                    const _LegendItem(
                      color: bodyFatColor,
                      label: '体脂率 (% · 右轴)',
                      dashed: true,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 230,
                  child: _DualAxisWeightBodyFatChart(
                    weights: weights,
                    bodyFats: bodyFats,
                    weightColor: weightColor,
                    bodyFatColor: bodyFatColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.dashed,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (dashed)
          Row(
            children: [
              Container(width: 7, height: 2.5, color: color),
              const SizedBox(width: 3),
              Container(width: 7, height: 2.5, color: color),
            ],
          )
        else
          Container(
            width: 16,
            height: 2.8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: context.tokens.muted,
          ),
        ),
      ],
    );
  }
}

class _DualAxisWeightBodyFatChart extends StatelessWidget {
  const _DualAxisWeightBodyFatChart({
    required this.weights,
    required this.bodyFats,
    required this.weightColor,
    required this.bodyFatColor,
  });

  final List<WeightEntry> weights;
  final List<BodyFatEntry> bodyFats;
  final Color weightColor;
  final Color bodyFatColor;

  static DateTime _dayOf(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  @override
  Widget build(BuildContext context) {
    if (weights.isEmpty && bodyFats.isEmpty) {
      return Center(
        child: Text(
          '该年份暂无体重与体脂率数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }

    // Aggregate by calendar day (average if multiple entries on the same day)
    final wByDay = <DateTime, List<double>>{};
    for (final e in weights) {
      wByDay.putIfAbsent(_dayOf(e.recordedAt), () => []).add(e.weightKg);
    }
    final bfByDay = <DateTime, List<double>>{};
    for (final e in bodyFats) {
      bfByDay.putIfAbsent(_dayOf(e.recordedAt), () => []).add(e.bodyFatPercent);
    }

    final days = {...wByDay.keys, ...bfByDay.keys}.toList()..sort();
    final wAvg = <DateTime, double>{
      for (final e in wByDay.entries)
        e.key: e.value.reduce((a, b) => a + b) / e.value.length,
    };
    final bfAvg = <DateTime, double>{
      for (final e in bfByDay.entries)
        e.key: e.value.reduce((a, b) => a + b) / e.value.length,
    };

    (double minV, double maxV) boundsOf(Iterable<double> vals, double pad) {
      if (vals.isEmpty) return (0.0, 1.0);
      final lo = vals.reduce(math.min);
      final hi = vals.reduce(math.max);
      final span = math.max(hi - lo, pad);
      return (lo - span * 0.18, hi + span * 0.18);
    }

    final (wMin, wMax) = boundsOf(wAvg.values, 2.0);
    final (bfMin, bfMax) = boundsOf(bfAvg.values, 2.0);

    double normW(double v) =>
        wMax == wMin ? 0.5 : ((v - wMin) / (wMax - wMin)).clamp(0.0, 1.0);
    double normBf(double v) =>
        bfMax == bfMin ? 0.5 : ((v - bfMin) / (bfMax - bfMin)).clamp(0.0, 1.0);
    double denormW(double n) => wMin + n * (wMax - wMin);
    double denormBf(double n) => bfMin + n * (bfMax - bfMin);

    final wSpots = <FlSpot>[];
    final bfSpots = <FlSpot>[];
    for (var i = 0; i < days.length; i++) {
      final d = days[i];
      if (wAvg.containsKey(d)) {
        wSpots.add(FlSpot(i.toDouble(), normW(wAvg[d]!)));
      }
      if (bfAvg.containsKey(d)) {
        bfSpots.add(FlSpot(i.toDouble(), normBf(bfAvg[d]!)));
      }
    }

    final hasW = wSpots.isNotEmpty;
    final hasBf = bfSpots.isNotEmpty;
    final maxX = math.max(days.length - 1, 1).toDouble();
    final surface = context.colors.surface;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: maxX,
        minY: 0,
        maxY: 1,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 0.25,
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.colors.outlineVariant.withValues(alpha: 0.28),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: hasW,
              reservedSize: 40,
              interval: 0.25,
              getTitlesWidget: (v, _) => Text(
                denormW(v).toStringAsFixed(1),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: weightColor,
                ),
              ),
            ),
          ),
          rightTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: hasBf,
              reservedSize: 42,
              interval: 0.25,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '${denormBf(v).toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: bodyFatColor,
                  ),
                ),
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
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => context.colors.surfaceContainerHighest,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((barSpot) {
                final idx = barSpot.x.round().clamp(0, days.length - 1);
                final dayStr = DateFormat('MM/dd').format(days[idx]);
                final isWeightBar = hasW && barSpot.barIndex == 0;
                if (isWeightBar) {
                  final val = wAvg[days[idx]] ?? denormW(barSpot.y);
                  return LineTooltipItem(
                    '$dayStr  体重 ${val.toStringAsFixed(1)} kg',
                    TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: weightColor,
                    ),
                  );
                } else {
                  final val = bfAvg[days[idx]] ?? denormBf(barSpot.y);
                  return LineTooltipItem(
                    '$dayStr  体脂 ${val.toStringAsFixed(1)}%',
                    TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: bodyFatColor,
                    ),
                  );
                }
              }).toList();
            },
          ),
        ),
        lineBarsData: [
          if (hasW)
            LineChartBarData(
              spots: wSpots,
              isCurved: wSpots.length > 2,
              color: weightColor,
              barWidth: 2.6,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: wSpots.length <= 24,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 3.5,
                  color: weightColor,
                  strokeWidth: 0,
                ),
              ),
            ),
          if (hasBf)
            LineChartBarData(
              spots: bfSpots,
              isCurved: bfSpots.length > 2,
              color: bodyFatColor,
              barWidth: 2.4,
              dashArray: [6, 4],
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: bfSpots.length <= 24,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 3.5,
                  color: surface,
                  strokeWidth: 2,
                  strokeColor: bodyFatColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
