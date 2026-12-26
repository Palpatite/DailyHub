import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_tokens.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/items/widgets/item_sheet.dart';
import 'package:streak/features/statistics/widgets/stat_donut.dart';
import 'package:streak/features/statistics/widgets/stat_kit.dart';

class ItemStatsView extends StatelessWidget {
  const ItemStatsView({super.key, required this.categoryFilter});

  final ItemCategory? categoryFilter;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ItemsController>();
    final now = DateTime.now();
    final active = controller.activeItems(category: categoryFilter, now: now);

    var expiredCount = 0;
    var soonCount = 0;
    var safeCount = 0;
    for (final item in active) {
      switch (item.urgency(now)) {
        case ItemUrgency.expired:
          expiredCount++;
        case ItemUrgency.expiringSoon:
          soonCount++;
        case ItemUrgency.safe:
          safeCount++;
      }
    }

    final donutEntries = <({String name, Color color, int count})>[
      if (safeCount > 0)
        (name: '安全', color: context.tokens.success, count: safeCount),
      if (soonCount > 0)
        (name: '临期', color: context.tokens.warning, count: soonCount),
      if (expiredCount > 0)
        (name: '已过期', color: context.tokens.danger, count: expiredCount),
    ];

    final months = List.generate(
      12,
      (i) => DateTime(now.year, now.month + i, 1),
    );
    final monthCounts = [
      for (final m in months)
        active
            .where((item) =>
                item.effectiveExpiryDate.year == m.year &&
                item.effectiveExpiryDate.month == m.month)
            .length,
    ];

    final urgent = active
        .where((i) => i.urgency(now) != ItemUrgency.safe)
        .take(5)
        .toList();

    final accent = context.colors.primary;
    final subSummary = (categoryFilter == null ||
            categoryFilter == ItemCategory.subscription)
        ? controller.subscriptionCostSummary(now: now)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (subSummary != null && subSummary.activeCount > 0) ...[
          StatReveal(
            child: StatCard(
              title: '订阅费用总览（人民币结算）',
              icon: LucideIcons.creditCard,
              color: accent,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.calendarRange,
                          color: accent,
                          value:
                              '¥${subSummary.monthlyEquivalentCny.toStringAsFixed(1)}',
                          label: '折合月均',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.wallet,
                          color: context.tokens.info,
                          value:
                              '¥${subSummary.annualFixedCny.toStringAsFixed(0)}',
                          label: '年化固定',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.bellRing,
                          color: context.tokens.warning,
                          value:
                              '¥${subSummary.upcoming30DaysCny.toStringAsFixed(0)}',
                          label: '未来30天待扣',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MiniStat(
                          icon: LucideIcons.receipt,
                          color: context.tokens.success,
                          value:
                              '¥${subSummary.oneTimeThisYearCny.toStringAsFixed(0)}',
                          label: '本年一次性',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        StatReveal(
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.package,
                    color: accent,
                    value: '${active.length}',
                    label: '在管总数',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.triangleAlert,
                    color: context.tokens.warning,
                    value: '$soonCount',
                    label: '临期预警',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MiniStat(
                    icon: LucideIcons.circleAlert,
                    color: context.tokens.danger,
                    value: '$expiredCount',
                    label: '已过期',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '健康状态分布',
            icon: LucideIcons.chartPie,
            color: accent,
            child: donutEntries.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        '暂无在管物品',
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
            title: '未来 12 个月到期分布',
            icon: LucideIcons.calendarClock,
            color: accent,
            child: SizedBox(
              height: 180,
              child: _Next12MonthsBars(
                months: months,
                counts: monthCounts,
                accent: accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StatReveal(
          child: StatCard(
            title: '近期重点关注',
            icon: LucideIcons.bellRing,
            color: context.tokens.warning,
            child: urgent.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text(
                        '太棒了，当前没有过期或临期物品',
                        style: TextStyle(color: context.tokens.muted),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < urgent.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: context.colors.outlineVariant
                                .withValues(alpha: 0.35),
                          ),
                        _UrgentRow(
                          item: urgent[i],
                          now: now,
                          onTap: () =>
                              showItemSheet(context, editing: urgent[i]),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _Next12MonthsBars extends StatelessWidget {
  const _Next12MonthsBars({
    required this.months,
    required this.counts,
    required this.accent,
  });

  final List<DateTime> months;
  final List<int> counts;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final maxCount = counts.fold<int>(0, math.max);
    if (maxCount == 0) {
      return Center(
        child: Text(
          '未来 12 个月内无到期物品',
          style: TextStyle(color: context.tokens.muted),
        ),
      );
    }
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: math.max(maxCount + 1, 3).toDouble(),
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
              interval: math.max(1, (maxCount / 4).ceil()).toDouble(),
              reservedSize: 28,
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: TextStyle(fontSize: 10, color: context.tokens.muted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= months.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${months[i].month}月',
                    style:
                        TextStyle(fontSize: 9.5, color: context.tokens.muted),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < months.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: counts[i].toDouble(),
                  width: 12,
                  borderRadius: BorderRadius.circular(5),
                  color: counts[i] > 0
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

class _UrgentRow extends StatelessWidget {
  const _UrgentRow({
    required this.item,
    required this.now,
    required this.onTap,
  });

  final TrackedItem item;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final urgency = item.urgency(now);
    final days = item.daysRemaining(now);
    final color = urgency == ItemUrgency.expired
        ? context.tokens.danger
        : context.tokens.warning;
    final tag = urgency == ItemUrgency.expired
        ? '已过期 ${-days} 天'
        : (days == 0 ? '今日到期' : '剩 $days 天');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Icon(
        switch (item.category) {
          ItemCategory.medicine => LucideIcons.pill,
          ItemCategory.electronics => LucideIcons.laptop,
          ItemCategory.consumable => LucideIcons.repeat,
          ItemCategory.subscription => LucideIcons.creditCard,
          ItemCategory.document => LucideIcons.idCard,
        },
        color: color,
        size: 19,
      ),
      title: Text(
        item.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${item.category.label} · 到期 ${DateFormat('yyyy-MM-dd').format(item.effectiveExpiryDate)}',
        style: TextStyle(fontSize: 12, color: context.tokens.muted),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          tag,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );
  }
}
