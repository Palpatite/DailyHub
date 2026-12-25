import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/core/models/syncable.dart';
import 'package:daily_hub/features/body/data/meal_entry.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class MealsController extends ChangeNotifier {
  MealsController() {
    _load();
  }

  final _uuid = const Uuid();
  List<MealEntry> _all = [];

  void _load() {
    _all = LocalStore.readBoxMaps(LocalStore.mealsBox)
        .map(MealEntry.fromMap)
        .toList();
  }

  void reload() {
    _load();
    notifyListeners();
  }

  List<MealEntry> get entries {
    final active = _all.where((e) => !e.isDeleted).toList()
      ..sort((a, b) => b.eatenAt.compareTo(a.eatenAt));
    return active;
  }

  List<MealEntry> mealsForDay(DateTime day) {
    final targetKey = dayKeyOf(day);
    final list = _all
        .where((e) => !e.isDeleted && dayKeyOf(e.eatenAt) == targetKey)
        .toList()
      ..sort((a, b) => a.eatenAt.compareTo(b.eatenAt));
    return list;
  }

  Map<String, List<MealEntry>> get mealsGroupedByDay {
    final grouped = <String, List<MealEntry>>{};
    for (final meal in entries) {
      final key = dayKeyOf(meal.eatenAt);
      grouped.putIfAbsent(key, () => []).add(meal);
    }
    final sortedKeys = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return {
      for (final k in sortedKeys)
        k: (grouped[k]!..sort((a, b) => a.eatenAt.compareTo(b.eatenAt))),
    };
  }

  Future<MealEntry> add({
    required MealType mealType,
    required String note,
    DateTime? eatenAt,
    String? imageLocalPath,
  }) async {
    final ts = nowUtcMs();
    final entry = MealEntry(
      id: _uuid.v4(),
      eatenAt: eatenAt ?? DateTime.now(),
      mealType: mealType,
      note: note.trim(),
      imageLocalPath: imageLocalPath,
      updatedAt: ts,
    );
    _all.add(entry);
    notifyListeners();
    await LocalStore.putBoxMap(LocalStore.mealsBox, entry.id, entry.toMap());
    return entry;
  }

  Future<void> update(MealEntry entry) async {
    final index = _all.indexWhere((e) => e.id == entry.id);
    if (index == -1) return;
    final updated = entry.copyWith(updatedAt: nowUtcMs());
    _all[index] = updated;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.mealsBox,
      updated.id,
      updated.toMap(),
    );
  }

  Future<void> softDelete(String id) async {
    final index = _all.indexWhere((e) => e.id == id);
    if (index == -1) return;
    final ts = nowUtcMs();
    final tombstone = _all[index].copyWith(updatedAt: ts, deletedAt: ts);
    _all[index] = tombstone;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.mealsBox,
      tombstone.id,
      tombstone.toMap(),
    );
  }
}
