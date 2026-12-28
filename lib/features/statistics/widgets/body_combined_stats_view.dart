import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/date_extensions.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/statistics/widgets/stat_kit.dart';

enum CombinedRange { days30, days90, year }

enum BodyTrendVerdict {
  fatLoss,
  muscleGain,
  recomp,
  muscleLossRisk,
  fatGain,
  steady;

  String get label => switch (this) {
        BodyTrendVerdict.fatLoss => '高效减脂',
        BodyTrendVerdict.muscleGain => '增肌塑形',
        BodyTrendVerdict.recomp => '体态重组',
        BodyTrendVerdict.muscleLossRisk => '注意肌肉流失',
        BodyTrendVerdict.fatGain => '脂肪增加',
        BodyTrendVerdict.steady => '趋势平稳',
      };

  String get detail => switch (this) {
        BodyTrendVerdict.fatLoss => '体重下降且体脂率同步降低',
        BodyTrendVerdict.muscleGain => '体重上升但体脂率下降，偏增肌趋势',
        BodyTrendVerdict.recomp => '体重基本不变而体脂率下降，减脂增肌',
        BodyTrendVerdict.muscleLossRisk => '体重下降但体脂率上升，注意蛋白质与力量训练',
        BodyTrendVerdict.fatGain => '体重与体脂率同步上升，注意控制热量',
        BodyTrendVerdict.steady => '体重与体脂率整体保持稳定',
      };
}

class PairedBodyPoint {
  const PairedBodyPoint({
    required this.day,
    required this.weightKg,
    required this.bodyFatPercent,
  });

  final DateTime day;
  final double weightKg;
  final double bodyFatPercent;

  double get fatMassKg => weightKg * bodyFatPercent / 100.0;
  double get leanMassKg => weightKg - fatMassKg;
}

class BodyTrendSummary {
  const BodyTrendSummary({
    required this.verdict,
    this.startDay,
    this.endDay,
    this.deltaWeightKg,
    this.deltaBodyFatPct,
    this.deltaLeanMassKg,
    this.deltaFatMassKg,
    required this.pairedPoints,
  });

  final BodyTrendVerdict? verdict;
  final DateTime? startDay;
  final DateTime? endDay;
  final double? deltaWeightKg;
  final double? deltaBodyFatPct;
  final double? deltaLeanMassKg;
  final double? deltaFatMassKg;
  final List<PairedBodyPoint> pairedPoints;

  static DateTime _dayOf(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static BodyTrendSummary compute(
    List<WeightEntry> weights,
    List<BodyFatEntry> bodyFats,
  ) {
    final wByDay = <DateTime, List<double>>{};
    for (final e in weights) {
      wByDay.putIfAbsent(_dayOf(e.recordedAt), () => []).add(e.weightKg);
    }
    final bfByDay = <DateTime, List<double>>{};
    for (final e in bodyFats) {
      bfByDay.putIfAbsent(_dayOf(e.recordedAt), () => []).add(e.bodyFatPercent);
    }

    final wDays = wByDay.keys.toList()..sort();
    final bfDays = bfByDay.keys.toList()..sort();
    double avg(List<double> v) => v.reduce((a, b) => a + b) / v.length;

    final double? dW = wDays.length >= 2
        ? avg(wByDay[wDays.last]!) - avg(wByDay[wDays.first]!)
        : null;
    final double? dBf = bfDays.length >= 2
        ? avg(bfByDay[bfDays.last]!) - avg(bfByDay[bfDays.first]!)
        : null;

    final pairedDays =
        wByDay.keys.where(bfByDay.containsKey).toList()..sort();
    final paired = [
      for (final d in pairedDays)
        PairedBodyPoint(
          day: d,
          weightKg: avg(wByDay[d]!),
          bodyFatPercent: avg(bfByDay[d]!),
        ),
    ];

    final double? dLean = paired.length >= 2
        ? paired.last.leanMassKg - paired.first.leanMassKg
        : null;
    final double? dFat = paired.length >= 2
        ? paired.last.fatMassKg - paired.first.fatMassKg
        : null;

    BodyTrendVerdict? verdict;
    if (dW != null && dBf != null) {
      const wTol = 0.3;
      const bfTol = 0.2;
      if (dBf <= -bfTol) {
        if (dW <= -wTol) {
          verdict = BodyTrendVerdict.fatLoss;
        } else if (dW >= wTol) {
          verdict = BodyTrendVerdict.muscleGain;
        } else {
          verdict = BodyTrendVerdict.recomp;
        }
      } else if (dBf >= bfTol) {
        if (dW <= -wTol) {
          verdict = BodyTrendVerdict.muscleLossRisk;
        } else {
          verdict = BodyTrendVerdict.fatGain;
        }
      } else {
        verdict = BodyTrendVerdict.steady;
      }
    }

    final allDays = {...wDays, ...bfDays}.toList()..sort();
    return BodyTrendSummary(
      verdict: verdict,
      startDay: allDays.isEmpty ? null : allDays.first,
      endDay: allDays.length < 2 ? null : allDays.last,
      deltaWeightKg: dW,
      deltaBodyFatPct: dBf,
      deltaLeanMassKg: dLean,
      deltaFatMassKg: dFat,
      pairedPoints: paired,
    );
  }
}

class BodyCombinedStatsView extends StatefulWidget {
  const BodyCombinedStatsView({super.key, required this.year});

  final int year;

  static const bodyFatColor = Color(0xFF0EA5E9);

  @override
  State<BodyCombinedStatsView> createState() => _BodyCombinedStatsViewState();
}

class _BodyCombinedStatsViewState extends State<BodyCombinedStatsView> {
  CombinedRange _range = CombinedRange.days90;

  (DateTime start, DateTime end) _bounds() {
    final now = AppClock.now();
    final isCurrentYear = widget.year == now.year;
    final end = isCurrentYear
        ? DateTime(now.year, now.month, now.day, 23, 59, 59, 999)
        : DateTime(widget.year, 12, 31, 23, 59, 59, 999);
    return switch (_range) {
      CombinedRange.days30 => (
          DateTime(end.year, end.month, end.day).addDays(-29),
          end,
        ),
      CombinedRange.days90 => (
          DateTime(end.year, end.month, end.day).addDays(-89),
          end,
        ),
      CombinedRange.year => (DateTime(widget.year, 1, 1), end),
    };
  }

  @override
  Widget build(BuildContext context) {
    final weightCtrl = context.watch<WeightController>();
    final bodyFatCtrl = Provider.of<BodyFatController?>(context);
    final weightColor = context.colors.primary;
    final (start, end) = _bounds();

    final weights = weightCtrl.inRange(start, end);
    final bodyFats =
        bodyFatCtrl?.inRange(start, end) ?? const <BodyFatEntry>[];
    final summary = BodyTrendSummary.compute(weights, bodyFats);

    final latestWeight = weights.isEmpty ? null : weights.last.weightKg;
    final latestBf = bodyFats.isEmpty ? null : bodyFats.last.bodyFatPercent;
    final double? fatMass = (latestWeight != null && latestBf != null)
        ? latestWeight * latestBf / 100.0
        : null;
    final double? leanMass =
        (latestWeight != null && fatMass != null) ? latestWeight - fatMass : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RangeSelector(
          selected: _range,
          onChanged: (r) => setState(() => _range = r),
        ),
        const SizedBox(height: 12),

        // 1. Stage trend diagnosis card
        if (summary.verdict != null) ...[
          StatReveal(
            child: _TrendDiagnosisCard(summary: summary),
          ),
          const SizedBox(height: 12),
        ],

        // 2. Latest body composition KPIs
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
                    color: BodyCombinedStatsView.bodyFatColor,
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

        // 3. Clean dual-axis weight vs body-fat line chart (no bulky dots)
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
                      color: BodyCombinedStatsView.bodyFatColor,
                      label: '体脂率 (% · 右轴)',
                      dashed: true,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 220,
                  child: _DualAxisWeightBodyFatChart(
                    weights: weights,
                    bodyFats: bodyFats,
                    weightColor: weightColor,
                    bodyFatColor: BodyCombinedStatsView.bodyFatColor,
                  ),
                ),
              ],
            ),
          ),
        ),

        // 4. Same-unit (Δkg) Lean Mass vs Fat Mass change chart
        if (summary.pairedPoints.length >= 2) ...[
          const SizedBox(height: 16),
          StatReveal(
            child: StatCard(
              title: '瘦体重 vs 脂肪重变化 (Δkg)',
              icon: LucideIcons.activity,
              color: context.tokens.success,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      _LegendItem(
                        color: context.tokens.success,
                        label: '瘦体重变化 (↑增肌)',
                        dashed: false,
                      ),
                      _LegendItem(
                        color: context.tokens.warning,
                        label: '脂肪重变化 (↓减脂)',
                        dashed: false,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 200,
                    child: _LeanVsFatDeltaChart(
                      points: summary.pairedPoints,
                      leanColor: context.tokens.success,
                      fatColor: context.tokens.warning,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.selected, required this.onChanged});

  final CombinedRange selected;
  final ValueChanged<CombinedRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    const items = [
      (CombinedRange.days30, '近30天'),
      (CombinedRange.days90, '近90天'),
      (CombinedRange.year, '全年'),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(items[i].$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 7),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected == items[i].$1
                      ? scheme.primary
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  items[i].$2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected == items[i].$1
                        ? scheme.onPrimary
                        : context.tokens.muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _TrendDiagnosisCard extends StatelessWidget {
  const _TrendDiagnosisCard({required this.summary});

  final BodyTrendSummary summary;

  @override
  Widget build(BuildContext context) {
    final verdict = summary.verdict!;
    final scheme = context.colors;
    final muted = context.tokens.muted;
    final verdictColor = switch (verdict) {
      BodyTrendVerdict.fatLoss => context.tokens.success,
      BodyTrendVerdict.muscleGain => scheme.primary,
      BodyTrendVerdict.recomp => BodyCombinedStatsView.bodyFatColor,
      BodyTrendVerdict.muscleLossRisk => context.tokens.warning,
      BodyTrendVerdict.fatGain => context.tokens.danger,
      BodyTrendVerdict.steady => muted,
    };

    String fmtDelta(double? v, String unit) {
      if (v == null) return '--';
      final clean = v.abs() < 0.05 ? 0.0 : v;
      final sign = clean > 0 ? '+' : '';
      return '$sign${clean.toStringAsFixed(1)}$unit';
    }

    final spanText = (summary.startDay != null && summary.endDay != null)
        ? '${DateFormat('MM/dd').format(summary.startDay!)} → ${DateFormat('MM/dd').format(summary.endDay!)}'
        : '';

    Widget deltaCell(String label, String val, {Color? color}) => Expanded(
          child: Column(
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: muted),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  val,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: color ?? scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: verdictColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    verdict.label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: verdictColor,
                    ),
                  ),
                ),
                const Spacer(),
                if (spanText.isNotEmpty)
                  Text(
                    spanText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              verdict.detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: muted),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                children: [
                  deltaCell(
                    'Δ体重',
                    fmtDelta(summary.deltaWeightKg, 'kg'),
                    color: scheme.primary,
                  ),
                  VerticalDivider(
                    width: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                  deltaCell(
                    'Δ体脂',
                    fmtDelta(summary.deltaBodyFatPct, '%'),
                    color: BodyCombinedStatsView.bodyFatColor,
                  ),
                  VerticalDivider(
                    width: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                  deltaCell(
                    'Δ瘦体重',
                    fmtDelta(summary.deltaLeanMassKg, 'kg'),
                    color: (summary.deltaLeanMassKg ?? 0) >= 0
                        ? context.tokens.success
                        : context.tokens.warning,
                  ),
                  VerticalDivider(
                    width: 1,
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                  deltaCell(
                    'Δ脂肪重',
                    fmtDelta(summary.deltaFatMassKg, 'kg'),
                    color: (summary.deltaFatMassKg ?? 0) <= 0
                        ? context.tokens.success
                        : context.tokens.warning,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
              Container(width: 7, height: 2.2, color: color),
              const SizedBox(width: 3),
              Container(width: 7, height: 2.2, color: color),
            ],
          )
        else
          Container(
            width: 16,
            height: 2.4,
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
          '当前区间暂无体重与体脂率数据',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }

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
          getTouchedSpotIndicator: (barData, spotIndexes) => spotIndexes
              .map(
                (_) => TouchedSpotIndicatorData(
                  FlLine(
                    color: (barData.color ?? weightColor).withValues(alpha: 0.35),
                    strokeWidth: 1,
                    dashArray: [3, 3],
                  ),
                  FlDotData(
                    show: true,
                    getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                      radius: 3.5,
                      color: barData.color ?? weightColor,
                      strokeWidth: 1.5,
                      strokeColor: context.colors.surface,
                    ),
                  ),
                ),
              )
              .toList(),
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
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
              preventCurveOverShooting: true,
              color: weightColor,
              barWidth: 2.2,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: wSpots.length <= 2,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 2.2,
                  color: weightColor,
                  strokeWidth: 0,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    weightColor.withValues(alpha: 0.12),
                    weightColor.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          if (hasBf)
            LineChartBarData(
              spots: bfSpots,
              isCurved: bfSpots.length > 2,
              preventCurveOverShooting: true,
              color: bodyFatColor,
              barWidth: 2.1,
              dashArray: [5, 4],
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: bfSpots.length <= 2,
                getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                  radius: 2.2,
                  color: bodyFatColor,
                  strokeWidth: 0,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LeanVsFatDeltaChart extends StatelessWidget {
  const _LeanVsFatDeltaChart({
    required this.points,
    required this.leanColor,
    required this.fatColor,
  });

  final List<PairedBodyPoint> points;
  final Color leanColor;
  final Color fatColor;

  @override
  Widget build(BuildContext context) {
    final baseLean = points.first.leanMassKg;
    final baseFat = points.first.fatMassKg;

    final leanSpots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].leanMassKg - baseLean),
    ];
    final fatSpots = [
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].fatMassKg - baseFat),
    ];

    final allVals = [
      0.0,
      for (final s in leanSpots) s.y,
      for (final s in fatSpots) s.y,
    ];
    final minV = allVals.reduce(math.min);
    final maxV = allVals.reduce(math.max);
    final absMax = math.max(math.max(minV.abs(), maxV.abs()), 0.5);
    final bound = (absMax * 1.25 * 2).ceilToDouble() / 2.0;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(points.length - 1, 1).toDouble(),
        minY: -bound,
        maxY: bound,
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: 0,
              color: context.tokens.muted.withValues(alpha: 0.45),
              strokeWidth: 1,
              dashArray: [4, 4],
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
                '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)}',
                style: TextStyle(fontSize: 10, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max((points.length / 4).ceilToDouble(), 1),
              getTitlesWidget: (v, _) {
                final i = v.round();
                if (i < 0 || i >= points.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('MM/dd').format(points[i].day),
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
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => context.colors.surfaceContainerHighest,
            getTooltipItems: (spots) => spots.map((s) {
              final idx = s.x.round().clamp(0, points.length - 1);
              final pt = points[idx];
              final dayStr = DateFormat('MM/dd').format(pt.day);
              final sign = s.y > 0 ? '+' : '';
              if (s.barIndex == 0) {
                return LineTooltipItem(
                  '$dayStr  瘦体重 ${pt.leanMassKg.toStringAsFixed(1)}kg ($sign${s.y.toStringAsFixed(1)})',
                  TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: leanColor,
                  ),
                );
              }
              return LineTooltipItem(
                '$dayStr  脂肪重 ${pt.fatMassKg.toStringAsFixed(1)}kg ($sign${s.y.toStringAsFixed(1)})',
                TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fatColor,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: leanSpots,
            isCurved: leanSpots.length > 2,
            preventCurveOverShooting: true,
            color: leanColor,
            barWidth: 2.2,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: leanSpots.length <= 2,
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                radius: 2.2,
                color: leanColor,
                strokeWidth: 0,
              ),
            ),
          ),
          LineChartBarData(
            spots: fatSpots,
            isCurved: fatSpots.length > 2,
            preventCurveOverShooting: true,
            color: fatColor,
            barWidth: 2.2,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: fatSpots.length <= 2,
              getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                radius: 2.2,
                color: fatColor,
                strokeWidth: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
