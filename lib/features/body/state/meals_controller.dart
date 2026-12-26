import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/meal_entry.dart';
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
  final bool _persist;
  List<MealEntry> _entries = [];

  List<MealEntry> get entries =>
      _entries.where((e) => !e.isDeleted).toList(growable: false);

  static DateTime _dayOf(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  List<MealEntry> entriesOnDay(DateTime day) {
    final target = _dayOf(day);
    return entries.where((e) => e.day == target).toList(growable: false);
  }

  int countOnDay(DateTime day) => entriesOnDay(day).length;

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

  Map<MealType, int> typeCountsInYear(int year) {
    final counts = {for (final t in MealType.values) t: 0};
    for (final e in inYear(year)) {
      counts[e.mealType] = (counts[e.mealType] ?? 0) + 1;
    }
    return counts;
  }

  Map<int, int> monthlyCounts(int year) {
    final counts = {for (var m = 1; m <= 12; m++) m: 0};
    for (final e in inYear(year)) {
      counts[e.eatenAt.month] = (counts[e.eatenAt.month] ?? 0) + 1;
    }
    return counts;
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
    DateTime? eatenAt,
    String photoPath = '',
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
      photoPath: photoPath.trim(),
      updatedAt: now,
    );
    _entries.add(entry);
    _sort();
    if (_persist) await LocalStore.writeMeal(entry);
    notifyListeners();
    return entry;
  }

  Future<void> updateMeal(
    String id, {
    MealType? mealType,
    String? description,
    DateTime? eatenAt,
    String? photoPath,
  }) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final updated = _entries[idx].copyWith(
      mealType: mealType,
      description: description?.trim(),
      eatenAt: eatenAt,
      photoPath: photoPath?.trim(),
      updatedAt: DateTime.now(),
    );
    _entries[idx] = updated;
    _sort();
    if (_persist) await LocalStore.writeMeal(updated);
    notifyListeners();
  }

  Future<void> deleteMeal(String id) async {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final now = DateTime.now();
    final tombstone = _entries[idx].copyWith(deletedAt: now, updatedAt: now);
    _entries[idx] = tombstone;
    if (_persist) await LocalStore.writeMeal(tombstone);
    notifyListeners();
  }

  void reload({bool notify = true}) {
    if (!_persist) return;
    _entries = LocalStore.readMeals();
    _sort();
    if (notify) notifyListeners();
  }

  void _sort() {
    _entries.sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
  }
}
