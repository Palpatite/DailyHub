import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/core/extensions/inset_extensions.dart';
import 'package:streak/core/widgets/app_confirm_dialog.dart';
import 'package:streak/core/widgets/entrance.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/body/widgets/weight_sheet.dart';
import 'package:streak/features/habits/widgets/habit_heatmap.dart';

class WeightDetailsPage extends StatefulWidget {
  const WeightDetailsPage({super.key, this.initialMode = HeatmapMode.month});

  final HeatmapMode initialMode;

  @override
  State<WeightDetailsPage> createState() => _WeightDetailsPageState();
}

class _WeightDetailsPageState extends State<WeightDetailsPage> {
  late HeatmapMode _mode;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  List<WeightEntry> _scoped(WeightController c) {
    final now = DateTime.now();
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final start = switch (_mode) {
      HeatmapMode.week || HeatmapMode.mini =>
        DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
      HeatmapMode.month =>
        DateTime(now.year, now.month, now.day).subtract(const Duration(days: 29)),
      HeatmapMode.year => DateTime(now.year, 1, 1),
    };
    return c.inRange(start, end);
  }

  Future<void> _confirmDelete(WeightController c, WeightEntry entry) async {
    final ok = await showAppConfirmDialog(
      context,
      title: '删除体重记录',
      message:
          '确定删除 ${DateFormat('yyyy-MM-dd').format(entry.recordedAt)} 的 ${entry.weightKg.toStringAsFixed(1)} kg 记录吗？',
      confirmLabel: '删除',
      icon: LucideIcons.trash2,
    );
    if (ok == true) await c.deleteWeight(entry.id);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WeightController>();
    final scoped = _scoped(controller);
    final scheme = context.colors;
    final all = controller.entries;

    final avg = scoped.isEmpty
        ? null
        : scoped.fold<double>(0, (s, e) => s + e.weightKg) / scoped.length;
    final minV = scoped.isEmpty
        ? null
        : scoped.map((e) => e.weightKg).reduce(math.min);
    final maxV = scoped.isEmpty
        ? null
        : scoped.map((e) => e.weightKg).reduce(math.max);

    return Scaffold(
      appBar: AppBar(
        title: const Text('体重详情'),
        actions: [
          IconButton(
            tooltip: '记录体重',
            icon: const Icon(LucideIcons.plus),
            onPressed: () => showWeightSheet(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: context.pagePadding(16, 8, 16, 36),
        children: [
          Entrance(
            child: _PeriodPills(
              mode: _mode,
              onChanged: (m) => setState(() => _mode = m),
            ),
          ),
          const SizedBox(height: 14),
          Entrance(
            index: 1,
            child: Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: '最新体重',
                    value: controller.latest == null
                        ? '--'
                        : '${controller.latest!.weightKg.toStringAsFixed(1)} kg',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    label: '区间均重',
                    value: avg == null ? '--' : '${avg.toStringAsFixed(1)} kg',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MetricTile(
                    label: '区间范围',
                    value: minV == null
                        ? '--'
                        : '${minV.toStringAsFixed(1)}~${maxV!.toStringAsFixed(1)}',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Entrance(
            index: 2,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '变化趋势',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 200,
                      child: _DetailWeightChart(
                        entries: scoped,
                        accent: scheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '历史记录（${all.length}）',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: context.tokens.muted,
            ),
          ),
          const SizedBox(height: 8),
          if (all.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(LucideIcons.scale,
                        size: 32, color: context.tokens.muted),
                    const SizedBox(height: 8),
                    Text(
                      '还没有体重记录，点右上角 + 开始第一条',
                      style: TextStyle(color: context.tokens.muted),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < all.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: scheme.outlineVariant.withValues(alpha: 0.35),
                      ),
                    ListTile(
                      title: Text(
                        '${all[i].weightKg.toStringAsFixed(1)} kg',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(
                        all[i].note.isEmpty
                            ? DateFormat('yyyy-MM-dd HH:mm')
                                .format(all[i].recordedAt)
                            : '${DateFormat('yyyy-MM-dd').format(all[i].recordedAt)} · ${all[i].note}',
                      ),
                      onTap: () => showWeightSheet(context, editing: all[i]),
                      trailing: IconButton(
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 18,
                          color: context.tokens.muted,
                        ),
                        onPressed: () => _confirmDelete(controller, all[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PeriodPills extends StatelessWidget {
  const _PeriodPills({required this.mode, required this.onChanged});

  final HeatmapMode mode;
  final ValueChanged<HeatmapMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    const options = [
      (HeatmapMode.week, '近 7 天'),
      (HeatmapMode.month, '近 30 天'),
      (HeatmapMode.year, '今年'),
    ];
    final index = options.indexWhere((o) => o.$1 == mode);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(-1 + index.toDouble(), 0),
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutBack,
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (value, label) in options)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: value == mode
                              ? scheme.onPrimary
                              : context.tokens.muted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailWeightChart extends StatelessWidget {
  const _DetailWeightChart({required this.entries, required this.accent});

  final List<WeightEntry> entries;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Center(
        child: Text(
          '当前时间段暂无体重数据',
          style: TextStyle(color: context.tokens.muted),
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
    final minY = (minV - span * 0.25).floorToDouble();
    final maxY = (maxV + span * 0.25).ceilToDouble();

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: math.max(spots.length - 1, 1).toDouble(),
        minY: minY,
        maxY: maxY == minY ? minY + 2 : maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.colors.outlineVariant.withValues(alpha: 0.3),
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
                v.toStringAsFixed(0),
                style: TextStyle(fontSize: 11, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: math.max((entries.length / 4).ceilToDouble(), 1),
              getTitlesWidget: (v, _) {
                final idx = v.round();
                if (idx < 0 || idx >= entries.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat('MM/dd').format(entries[idx].recordedAt),
                    style: TextStyle(fontSize: 10.5, color: context.tokens.muted),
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
            barWidth: 3,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length <= 20),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  accent.withValues(alpha: 0.25),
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
