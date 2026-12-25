import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/core/models/syncable.dart';
import 'package:daily_hub/features/body/data/weight_entry.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

enum WeightRange { days7, days30, days90, all }

class WeightController extends ChangeNotifier {
  WeightController() {
    _load();
  }

  final _uuid = const Uuid();
  List<WeightEntry> _all = [];

  void _load() {
    _all = LocalStore.readBoxMaps(LocalStore.weightsBox)
        .map(WeightEntry.fromMap)
        .toList();
  }

  void reload() {
    _load();
    notifyListeners();
  }

  List<WeightEntry> get entries {
    final active = _all.where((e) => !e.isDeleted).toList()
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    return active;
  }

  WeightEntry? get latest {
    final active = entries;
    return active.isEmpty ? null : active.last;
  }

  double? get deltaFromPrevious {
    final active = entries;
    if (active.length < 2) return null;
    return active.last.weightKg - active[active.length - 2].weightKg;
  }

  List<WeightEntry> entriesForRange(WeightRange range, {DateTime? now}) {
    final active = entries;
    if (range == WeightRange.all) return active;
    final anchor = now ?? DateTime.now();
    final days = switch (range) {
      WeightRange.days7 => 7,
      WeightRange.days30 => 30,
      WeightRange.days90 => 90,
      WeightRange.all => 0,
    };
    final cutoff = anchor.subtract(Duration(days: days));
    return active.where((e) => !e.recordedAt.isBefore(cutoff)).toList();
  }

  Future<WeightEntry> add({
    required double weightKg,
    DateTime? recordedAt,
    String? note,
  }) async {
    final ts = nowUtcMs();
    final entry = WeightEntry(
      id: _uuid.v4(),
      recordedAt: recordedAt ?? DateTime.now(),
      weightKg: weightKg,
      note: note?.trim().isEmpty == true ? null : note?.trim(),
      updatedAt: ts,
    );
    _all.add(entry);
    notifyListeners();
    await LocalStore.putBoxMap(LocalStore.weightsBox, entry.id, entry.toMap());
    return entry;
  }

  Future<void> update(WeightEntry entry) async {
    final index = _all.indexWhere((e) => e.id == entry.id);
    if (index == -1) return;
    final updated = entry.copyWith(updatedAt: nowUtcMs());
    _all[index] = updated;
    notifyListeners();
    await LocalStore.putBoxMap(
      LocalStore.weightsBox,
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
      LocalStore.weightsBox,
      tombstone.id,
      tombstone.toMap(),
    );
  }
}
