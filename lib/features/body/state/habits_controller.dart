import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/core/models/syncable.dart';
import 'package:daily_hub/features/body/data/habit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class HabitsController extends ChangeNotifier {
  HabitsController() {
    _load();
  }

  final _uuid = const Uuid();
  List<Habit> _all = [];

  void _load() {
    _all = LocalStore.readBoxMaps(LocalStore.habitsBox)
        .map(Habit.fromMap)
        .toList();
  }

  void reload() {
    _load();
    notifyListeners();
  }

  List<Habit> get activeHabits {
    final list = _all.where((h) => !h.isDeleted && !h.archived).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Future<Habit> create({
    required String name,
    String icon = 'flame',
    required int colorValue,
  }) async {
    final ts = nowUtcMs();
    final habit = Habit(
      id: _uuid.v4(),
      name: name.trim(),
      icon: icon,
      colorValue: colorValue,
      createdAt: ts,
      updatedAt: ts,
    );
    _all.add(habit);
    notifyListeners();
    await LocalStore.putBoxMap(LocalStore.habitsBox, habit.id, habit.toMap());
    return habit;
  }

  Future<void> update(Habit habit) async {
    final index = _all.indexWhere((h) => h.id == habit.id);
    if (index == -1) return;
    final updated = habit.copyWith(updatedAt: nowUtcMs());
    _all[index] = updated;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.habitsBox,
      updated.id,
      updated.toMap(),
    );
  }

  Future<void> toggleDay(String habitId, DateTime day) async {
    final index = _all.indexWhere((h) => h.id == habitId);
    if (index == -1) return;
    final existing = _all[index];
    final key = dayKeyOf(day);
    final currentlyDone = existing.completions[key]?.done == true;
    final ts = nowUtcMs();
    final nextCompletions = Map<String, CompletionRecord>.from(
      existing.completions,
    )..[key] = CompletionRecord(done: !currentlyDone, updatedAt: ts);

    final updated = existing.copyWith(
      completions: nextCompletions,
      updatedAt: ts,
    );
    _all[index] = updated;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.habitsBox,
      updated.id,
      updated.toMap(),
    );
  }

  Future<void> softDelete(String habitId) async {
    final index = _all.indexWhere((h) => h.id == habitId);
    if (index == -1) return;
    final ts = nowUtcMs();
    final tombstone = _all[index].copyWith(updatedAt: ts, deletedAt: ts);
    _all[index] = tombstone;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.habitsBox,
      tombstone.id,
      tombstone.toMap(),
    );
  }
}
