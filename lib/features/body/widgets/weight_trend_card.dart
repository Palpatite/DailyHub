import 'package:daily_hub/app/theme/app_tokens.dart';
import 'package:daily_hub/core/widgets/hub_card.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class WeightTrendCard extends StatefulWidget {
  const WeightTrendCard({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  State<WeightTrendCard> createState() => _WeightTrendCardState();
}

class _WeightTrendCardState extends State<WeightTrendCard> {
  WeightRange _range = WeightRange.days30;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WeightController>();
    final latest = controller.latest;
    final delta = controller.deltaFromPrevious;
    final points = controller.entriesForRange(_range);
    final accent = context.colors.primary;
    final tokens = context.tokens;

    return HubCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.scale, size: 18, color: accent),
              const SizedBox(width: 8),
              const Text(
                '体重趋势',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: widget.onAdd,
                icon: Icon(LucideIcons.plus, size: 18, color: accent),
                tooltip: '记录体重',
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (latest == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  '点击右上角 + 记录第一条体重，自动生成变化曲线',
                  style: TextStyle(color: tokens.muted, fontSize: 13),
                ),
              ),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${latest.weightKg.toStringAsFixed(1)} kg',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                if (delta != null) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: (delta <= 0 ? tokens.success : tokens.warning)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} kg',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: delta <= 0 ? tokens.success : tokens.warning,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            _RangePills(
              selected: _range,
              onSelect: (r) => setState(() => _range = r),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 140,
              child: points.isEmpty
                  ? Center(
                      child: Text(
                        '该时间段暂无记录',
                        style: TextStyle(color: tokens.muted, fontSize: 13),
                      ),
                    )
                  : _buildChart(points, accent, tokens),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChart(
    List<dynamic> points,
    Color accent,
    AppTokens tokens,
  ) {
    final spots = <FlSpot>[
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), (points[i].weightKg as double)),
    ];
    final weights = spots.map((s) => s.y);
    final minW = weights.reduce((a, b) => a < b ? a : b);
    final maxW = weights.reduce((a, b) => a > b ? a : b);
    final yPad = (maxW - minW) < 1 ? 1.0 : (maxW - minW) * 0.2;

    final isSingle = spots.length == 1;

    return LineChart(
      LineChartData(
        minX: isSingle ? -0.5 : 0,
        maxX: isSingle ? 0.5 : (spots.length - 1).toDouble(),
        minY: minW - yPad,
        maxY: maxW + yPad,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: yPad,
          getDrawingHorizontalLine: (_) => FlLine(
            color: tokens.cardBorder,
            strokeWidth: 1,
          ),
        ),
        titlesData: const FlTitlesData(show: false),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: spots.length > 2,
            color: accent,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(show: spots.length <= 12),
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

class _RangePills extends StatelessWidget {
  const _RangePills({required this.selected, required this.onSelect});

  final WeightRange selected;
  final ValueChanged<WeightRange> onSelect;

  static const _labels = {
    WeightRange.days7: '7天',
    WeightRange.days30: '30天',
    WeightRange.days90: '90天',
    WeightRange.all: '全部',
  };

  @override
  Widget build(BuildContext context) {
    final accent = context.colors.primary;
    final muted = context.tokens.muted;
    return Row(
      children: [
        for (final range in WeightRange.values) ...[
          GestureDetector(
            onTap: () => onSelect(range),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: selected == range
                    ? accent.withValues(alpha: 0.14)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                _labels[range]!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      selected == range ? FontWeight.w600 : FontWeight.w500,
                  color: selected == range ? accent : muted,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ],
    );
  }
}
