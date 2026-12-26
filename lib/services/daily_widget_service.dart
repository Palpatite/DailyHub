import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/core/utils/app_dirs.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/services/home_widget_service.dart';

class DailyWidgetService {
  const DailyWidgetService._();

  static const overviewProvider = 'DailyOverviewWidgetProvider';
  static const itemExpiryProvider = 'ItemExpiryWidgetProvider';

  static String _itemUrgencyName(ItemUrgency urgency) => switch (urgency) {
        ItemUrgency.expired => 'expired',
        ItemUrgency.expiringSoon => 'warning',
        ItemUrgency.safe => 'safe',
      };

  static String _itemRemainingLabel(TrackedItem item, DateTime now) {
    final days = item.daysRemaining(now);
    if (days < 0) return '已过期 ${-days} 天';
    if (days == 0) return '今日到期';
    return '剩 $days 天';
  }

  static List<TrackedItem> _sortedActiveItems(
    List<TrackedItem> items,
    DateTime now,
  ) {
    final list = items.where((i) => i.isActive).toList();
    list.sort((a, b) {
      final ua = a.urgency(now).index;
      final ub = b.urgency(now).index;
      if (ua != ub) return ua.compareTo(ub);
      final da = a.daysRemaining(now);
      final db = b.daysRemaining(now);
      if (da != db) return da.compareTo(db);
      return a.name.compareTo(b.name);
    });
    return list;
  }

  static String urgentSummaryOf(List<TrackedItem> items, {DateTime? now}) {
    final ref = now ?? DateTime.now();
    var expired = 0;
    var warning = 0;
    for (final item in items) {
      if (!item.isActive) continue;
      final u = item.urgency(ref);
      if (u == ItemUrgency.expired) {
        expired++;
      } else if (u == ItemUrgency.expiringSoon) {
        warning++;
      }
    }
    if (expired == 0 && warning == 0) return '';
    if (expired > 0 && warning > 0) return '$expired 项过期 · $warning 项临期';
    if (expired > 0) return '$expired 项已过期';
    return '$warning 项临期提醒';
  }

  static String encodeOverview({
    required List<WeightEntry> weights,
    required List<MealEntry> meals,
    required int dailyCalorieGoal,
    required List<TrackedItem> items,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);

    final activeWeights = weights.where((w) => !w.isDeleted).toList()
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    final latestWeight = activeWeights.isEmpty ? null : activeWeights.first;
    final prevWeight = activeWeights.length < 2 ? null : activeWeights[1];
    final weightDelta = (latestWeight != null && prevWeight != null)
        ? latestWeight.weightKg - prevWeight.weightKg
        : null;

    final todayMeals = meals
        .where((m) => !m.isDeleted && m.day == today)
        .toList(growable: false);
    final todayCalories =
        todayMeals.fold<int>(0, (sum, m) => sum + (m.calories ?? 0));

    final urgent = _sortedActiveItems(items, ref)
        .where((i) => i.urgency(ref) != ItemUrgency.safe)
        .take(3)
        .toList(growable: false);

    return jsonEncode({
      'dateLabel': DateFormat('M月d日').format(ref),
      'weightKg': latestWeight?.weightKg,
      'weightDelta': weightDelta,
      'todayCalories': todayCalories,
      'calorieGoal': dailyCalorieGoal,
      'mealCount': todayMeals.length,
      'urgentItems': [
        for (final item in urgent)
          {
            'id': item.id,
            'name': item.name,
            'category': item.category.name,
            'daysRemaining': item.daysRemaining(ref),
            'urgency': _itemUrgencyName(item.urgency(ref)),
            'label': _itemRemainingLabel(item, ref),
          },
      ],
      'timestamp': ref.millisecondsSinceEpoch,
    });
  }

  static String encodeItemExpiry({
    required List<TrackedItem> items,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final sorted = _sortedActiveItems(items, ref);
    var expiredCount = 0;
    var warningCount = 0;
    for (final item in sorted) {
      final u = item.urgency(ref);
      if (u == ItemUrgency.expired) expiredCount++;
      if (u == ItemUrgency.expiringSoon) warningCount++;
    }

    return jsonEncode({
      'expiredCount': expiredCount,
      'warningCount': warningCount,
      'totalCount': sorted.length,
      'items': [
        for (final item in sorted.take(12))
          {
            'id': item.id,
            'name': item.name,
            'category': item.category.name,
            'daysRemaining': item.daysRemaining(ref),
            'urgency': _itemUrgencyName(item.urgency(ref)),
            'expiryDate': DateFormat('yyyy-MM-dd').format(item.effectiveExpiryDate),
            'label': _itemRemainingLabel(item, ref),
          },
      ],
      'timestamp': ref.millisecondsSinceEpoch,
    });
  }

  static Future<void> syncAll({
    required List<WeightEntry> weights,
    required List<MealEntry> meals,
    required int dailyCalorieGoal,
    required List<TrackedItem> items,
  }) async {
    if (!hasHomeWidgets) return;
    try {
      await HomeWidgetService.prepare();
      await HomeWidget.saveWidgetData<String>(
        'daily_overview_data',
        encodeOverview(
          weights: weights,
          meals: meals,
          dailyCalorieGoal: dailyCalorieGoal,
          items: items,
        ),
      );
      await HomeWidget.saveWidgetData<String>(
        'item_expiry_data',
        encodeItemExpiry(items: items),
      );
      await HomeWidget.updateWidget(
        androidName: overviewProvider,
        iOSName: overviewProvider,
      );
      await HomeWidget.updateWidget(
        androidName: itemExpiryProvider,
        iOSName: itemExpiryProvider,
      );
    } catch (e) {
      debugPrint('DailyHub widgets sync failed: $e');
    }
  }

  static Future<void> syncFromStore() async {
    if (!hasHomeWidgets) return;
    try {
      await syncAll(
        weights: LocalStore.readWeights(),
        meals: LocalStore.readMeals(),
        dailyCalorieGoal:
            LocalStore.setting(MealsController.dailyCalorieGoalKey, 0),
        items: LocalStore.readItems(),
      );
    } catch (e) {
      debugPrint('DailyHub widgets syncFromStore failed: $e');
    }
  }
}
