import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
import 'package:streak/services/daily_widget_service.dart';
import 'package:uuid/uuid.dart';

class MealsController extends ChangeNotifier {
  MealsController({List<MealEntry>? initialEntries, bool persist = true})
      : _persist = persist {
    if (initialEntries != null) {
      _entries = List<MealEntry>.of(initialEntries);
      _sort();
    } else if (_persist) {
      reload(notify: false);
    }
  }

  static const _uuid = Uuid();
  static const dailyCalorieGoalKey = 'dailyCalorieGoal';
  static const dailyCalorieGoalUpdatedAtKey = 'dailyCalorieGoalUpdatedAt';

  final bool _persist;
  List<MealEntry> _entries = [];
  int _dailyCalorieGoal = 0;

  List<MealEntry> get entries =>
      _entries.where((e) => !e.isDeleted).toList(growable: false);

  int get dailyCalorieGoal => _dailyCalorieGoal;

  Future<void> setDailyCalorieGoal(int kcal) async {
    final clamped = kcal.clamp(0, 20000);
    _dailyCalorieGoal = clamped;
    if (_persist) {
      await LocalStore.writeSetting(dailyCalorieGoalKey, clamped);
      await LocalStore.writeSetting(
        dailyCalorieGoalUpdatedAtKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      LocalStore.notifyExternalChange();
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
  }

  static DateTime _dayOf(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  List<MealEntry> entriesOnDay(DateTime day) {
    final target = _dayOf(day);
    return entries.where((e) => e.day == target).toList(growable: false);
  }

  int countOnDay(DateTime day) => entriesOnDay(day).length;

  int caloriesOnDay(DateTime day) => entriesOnDay(day)
      .fold<int>(0, (sum, e) => sum + (e.calories ?? 0));

  Map<DateTime, List<MealEntry>> entriesByDay() {
    final grouped = <DateTime, List<MealEntry>>{};
    for (final e in entries) {
      grouped.putIfAbsent(e.day, () => []).add(e);
    }
    return grouped;
  }

  List<MealEntry> inYear(int year) =>
      entries.where((e) => e.eatenAt.year == year).toList(growable: false);

  Map<DateTime, int> dailyCountsInYear(int year) {
    final map = <DateTime, int>{};
    for (final e in inYear(year)) {
      map[e.day] = (map[e.day] ?? 0) + 1;
    }
    return map;
  }

  Map<DateTime, int> dailyCaloriesInYear(int year) {
    final map = <DateTime, int>{};
    for (final e in inYear(year)) {
      final cal = e.calories ?? 0;
      if (cal > 0) {
        map[e.day] = (map[e.day] ?? 0) + cal;
      }
    }
    return map;
  }

  double? averageDailyCaloriesInYear(int year) {
    final daily = dailyCaloriesInYear(year);
    if (daily.isEmpty) return null;
    final total = daily.values.fold<int>(0, (a, b) => a + b);
    return total / daily.length;
  }

  Map<MealType, int> typeCountsInYear(int year) {
    final counts = {for (final t in MealType.values) t: 0};
    for (final e in inYear(year)) {
      counts[e.mealType] = (counts[e.mealType] ?? 0) + 1;
    }
    return counts;
  }

  Map<MealType, int> caloriesByTypeInYear(int year) {
    final totals = {for (final t in MealType.values) t: 0};
    for (final e in inYear(year)) {
      totals[e.mealType] = (totals[e.mealType] ?? 0) + (e.calories ?? 0);
    }
    return totals;
  }

  Map<int, int> monthlyCounts(int year) {
    final counts = {for (var m = 1; m <= 12; m++) m: 0};
    for (final e in inYear(year)) {
      counts[e.eatenAt.month] = (counts[e.eatenAt.month] ?? 0) + 1;
    }
    return counts;
  }

  int longestStreakInYear(int year) {
    final days = dailyCountsInYear(year).keys.toList()..sort();
    if (days.isEmpty) return 0;
    var best = 1;
    var run = 1;
    for (var i = 1; i < days.length; i++) {
      if (days[i].difference(days[i - 1]).inDays == 1) {
        run++;
        if (run > best) best = run;
      } else {
        run = 1;
      }
    }
    return best;
  }

  int currentStreak([DateTime? today]) {
    final days = {for (final e in entries) e.day};
    var cursor = _dayOf(today ?? DateTime.now());
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  Future<MealEntry> addMeal({
    required MealType mealType,
    required String description,
    int? calories,
    DateTime? eatenAt,
    String photoPath = '',
    String photoHash = '',
  }) async {
    final trimmed = description.trim();
    if (trimmed.isEmpty && photoPath.trim().isEmpty) {
      throw ArgumentError('Meal description or photo is required');
    }
    final now = DateTime.now();
    final entry = MealEntry(
      id: _uuid.v4(),
      eatenAt: eatenAt ?? now,
      mealType: mealType,
      description: trimmed,
      calories: calories != null && calories > 0 ? calories : null,
      photoPath: photoPath.trim(),
      photoHash: photoHash.trim(),
      updatedAt: now,
    );
    _entries.add(entry);
    _sort();
    if (_persist) {
      await LocalStore.writeMeal(entry);
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
    return entry;
  }

  Future<void> updateMeal(
    String id, {
    MealType? mealType,
    String? description,
    int? calories,
    bool clearCalories = false,
    DateTime? eatenAt,
    String? photoPath,
    String? photoHash,
  }) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final updated = _entries[idx].copyWith(
      mealType: mealType,
      description: description?.trim(),
      calories: calories != null && calories > 0 ? calories : null,
      clearCalories: clearCalories || (calories != null && calories <= 0),
      eatenAt: eatenAt,
      photoPath: photoPath?.trim(),
      photoHash: photoHash?.trim(),
      updatedAt: DateTime.now(),
    );
    _entries[idx] = updated;
    _sort();
    if (_persist) {
      await LocalStore.writeMeal(updated);
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
  }

  Future<void> deleteMeal(String id) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _entries[idx].copyWith(deletedAt: now, updatedAt: now);
    _entries[idx] = tombstone;
    if (_persist) {
      await LocalStore.writeMeal(tombstone);
      unawaited(DailyWidgetService.syncFromStore());
    }
    notifyListeners();
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _entries = LocalStore.readMeals();
    _dailyCalorieGoal = LocalStore.setting(dailyCalorieGoalKey, 0);
    _sort();
    if (notify) notifyListeners();
  }

  void _sort() {
    _entries.sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
  }
}
